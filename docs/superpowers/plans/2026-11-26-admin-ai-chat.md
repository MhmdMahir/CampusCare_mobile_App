# Admin AI Chat Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** A pull-up chat panel on the admin Dashboard that answers questions about reports, tasks, venues, overdue work and staff workload from live Supabase data.

**Architecture:** A Supabase Edge Function `chat` holds the OpenRouter key, the system prompt and the tool definitions. It runs a tool-calling loop against OpenRouter and executes tools as Supabase queries using the caller's JWT, so RLS applies. Flutter sends one `functions.invoke('chat', body: {'message': text})` per question and renders the reply in a `DraggableScrollableSheet`.

**Tech Stack:** Flutter (Dart ^3.12), `supabase_flutter` ^2.18.3 (already installed), Supabase Edge Functions (Deno, TypeScript), `jsr:@supabase/supabase-js@2`, OpenRouter chat completions API (OpenAI-compatible).

**Spec:** `docs/superpowers/specs/2026-11-26-admin-ai-chat-design.md`

## Global Constraints

- No comments in any new or modified code, Dart or TypeScript (assignment rule). Explanations go in commit messages or chat.
- Do not run commands or edit files beyond what a step says; the user reviews each task.
- OpenRouter key only in Supabase secrets as `OPENROUTER_KEY`. Never in the app, never committed.
- Model from secret `OPENROUTER_MODEL`, default `google/gemini-2.5-flash-lite`.
- Limits: 5 tool rounds, list limit clamped to 1..50 (default 10), `max_tokens: 800`, user message 1..1000 chars after trim.
- Admin only: role read server-side from the users table. The app never sends a role.
- Report statuses: `pending`, `inProgress`, `resolved`, `invalid`. Task statuses: `open`, `inProgress`, `pendingReview`, `rework`, `completed`. (From `lib/shared/models/report.dart:5` and `lib/shared/models/task.dart:6`.)
- Do not add Dart packages. `supabase_flutter` already covers `functions.invoke`.

## Review Focus

1. Signed-in non-admin calls the function → 403, panel shows "The assistant is only available for admins." (tested in Task 2 and Task 3)
2. Model sends malformed tool arguments or an unknown tool name → tool returns `{error}` to the model, request still succeeds. (Task 1)
3. No matching rows (no overdue tasks) → tool returns `[]` or `{count: 0}`, the AI says so instead of inventing numbers. (Task 1 `workload([])`, Task 4 manual check)
4. OpenRouter error, rate limit, or no internet → user sees a readable message, the panel never shows a stack trace or stays stuck loading. (Task 3)
5. Empty message, or tapping send twice while waiting → nothing is sent, the button is disabled while loading. (Task 3)

---

### Task 0: Verify schema with the Supabase connector

No code. Results feed Tasks 1 and 2.

- [ ] **Step 1: List tables and columns** for `reports`, `tasks`, `venues` and the users table via the Supabase MCP connector.
Expected columns (from the Dart `toMap()` keys): `reports(id, title, venue, room, category, reported_by, submitted_at, status, description, reject_reason)`, `tasks(id, title, report_id, assignee, due_date, priority, status, instructions, reject_reason)`, users table with `email` and `role` (values like `admin`).
- [ ] **Step 2: Check** that a foreign key `tasks.report_id → reports.id` exists and that RLS is enabled on all four tables, with a policy letting a signed-in user read their own users row.
- [ ] **Step 3: Record differences.** If any name differs, replace it in Tasks 1 and 2 of this file before starting them. If RLS is off or the FK is missing, stop and tell the user.

---

### Task 1: Tool definitions and pure helpers

**Files:**
- Create: `supabase/config.toml`, `supabase/functions/chat/` (via CLI)
- Create: `supabase/functions/chat/tools.ts`
- Test: `supabase/functions/chat/tools_test.ts`

**Interfaces:**
- Produces (all exported from `tools.ts`):
  - `REPORT_STATUS: string[]`, `TASK_STATUS: string[]`
  - `toolsFor(role: string | null): Tool[]`: all 7 tools for `'admin'`, `[]` otherwise
  - `clampLimit(n: unknown): number`: default 10, clamped to 1..50
  - `parseArgs(raw: string | undefined): Record<string, unknown>`: `{}` on empty or invalid JSON
  - `isOverdue(t: { status: string; due_date: string }, now: Date): boolean`
  - `workload(rows: { assignee: string | null; status: string; due_date: string }[], now: Date): Workload[]` where `Workload = { assignee: string; overdue: number; open: number; inProgress: number; pendingReview: number; rework: number; completed: number }`
  - `runTool(sb: SupabaseClient, name: string, args: Record<string, unknown>, now: Date): Promise<unknown>`

- [ ] **Step 1: Scaffold** (user runs if CLI missing: `brew install supabase/tap/supabase`, `supabase login`)

Run: `supabase init && supabase link --project-ref gxuddxxqlkqkujnatpqi && supabase functions new chat`
Expected: `supabase/functions/chat/index.ts` exists.

- [ ] **Step 2: Write the failing tests** in `tools_test.ts`

```ts
import { assertEquals } from 'jsr:@std/assert';
import { clampLimit, isOverdue, parseArgs, toolsFor, workload } from './tools.ts';

const now = new Date('2026-11-26T12:00:00Z');

Deno.test('toolsFor gives admins all seven tools and others none', () => {
  assertEquals(toolsFor('admin').map((t) => t.function.name).sort(), [
    'count_reports', 'count_tasks', 'list_reports', 'list_tasks', 'list_venues', 'overdue_tasks', 'staff_workload',
  ]);
  assertEquals(toolsFor('student'), []);
  assertEquals(toolsFor(null), []);
});

Deno.test('clampLimit', () => {
  assertEquals(clampLimit(undefined), 10);
  assertEquals(clampLimit(500), 50);
  assertEquals(clampLimit(0), 1);
  assertEquals(clampLimit('abc'), 10);
});

Deno.test('parseArgs survives bad JSON', () => {
  assertEquals(parseArgs('{"status":"open"}'), { status: 'open' });
  assertEquals(parseArgs('not json'), {});
  assertEquals(parseArgs(undefined), {});
});

Deno.test('isOverdue', () => {
  assertEquals(isOverdue({ status: 'inProgress', due_date: '2026-11-25T00:00:00Z' }, now), true);
  assertEquals(isOverdue({ status: 'completed', due_date: '2026-11-25T00:00:00Z' }, now), false);
  assertEquals(isOverdue({ status: 'open', due_date: '2026-11-27T00:00:00Z' }, now), false);
});

Deno.test('workload groups by assignee, sorts by overdue then inProgress', () => {
  const rows = [
    { assignee: 'Kumar', status: 'inProgress', due_date: '2026-11-20T00:00:00Z' },
    { assignee: 'Kumar', status: 'completed', due_date: '2026-11-20T00:00:00Z' },
    { assignee: 'Aisyah', status: 'inProgress', due_date: '2026-12-01T00:00:00Z' },
    { assignee: 'Aisyah', status: 'inProgress', due_date: '2026-12-02T00:00:00Z' },
    { assignee: null, status: 'open', due_date: '2026-12-05T00:00:00Z' },
  ];
  const w = workload(rows, now);
  assertEquals(w.map((x) => x.assignee), ['Kumar', 'Aisyah', 'Unassigned']);
  assertEquals(w[0], { assignee: 'Kumar', overdue: 1, open: 0, inProgress: 1, pendingReview: 0, rework: 0, completed: 1 });
  assertEquals(w[1].inProgress, 2);
  assertEquals(workload([], now), []);
});
```

- [ ] **Step 3: Run to verify they fail**

Run: `deno test supabase/functions/chat/`
Expected: FAIL, module `./tools.ts` not found.

- [ ] **Step 4: Implement `tools.ts`**

- Tool schema shape: `{ type: 'function', function: { name, description, parameters: { type: 'object', properties } } }`.
- `count_reports(status?)`, `list_reports(status?, limit?)`: order `submitted_at` desc. `count_tasks(status?)`, `list_tasks(status?, limit?)`: order `due_date` asc. Status params use `enum: REPORT_STATUS` or `TASK_STATUS`. `list_venues()`. `overdue_tasks(limit?)`: `.lt('due_date', now.toISOString()).neq('status', 'completed')`, order `due_date` asc. `staff_workload()`: select `assignee, status, due_date` (limit 1000), return `workload(rows, now)`.
- Columns: reports `id, title, venue, room, category, reported_by, submitted_at, status, description, reject_reason`; tasks `id, title, report_id, assignee, due_date, priority, status, instructions, reject_reason, reports(title, venue, room)`. Never `photo_path` / `completion_photo_path`.
- Counts use `select('*', { count: 'exact', head: true })`.
- `runTool` returns `{ error: message }` on a Supabase error and `{ error: 'unknown tool <name>' }` for unknown names. It never throws.
- Null assignee is grouped as `'Unassigned'`.
- Tool descriptions say what each returns, e.g. `staff_workload`: "Task counts per assignee by status plus how many are overdue. Use for questions about who is behind or busy."

- [ ] **Step 5: Run tests to verify they pass**

Run: `deno test supabase/functions/chat/`
Expected: 5 passed.

- [ ] **Step 6: Commit**

```bash
git add supabase/config.toml supabase/functions/chat/tools.ts supabase/functions/chat/tools_test.ts
git commit -m "feat: chat edge function tool definitions and helpers"
```

---

### Task 2: Edge Function handler (auth, role gate, tool loop) and deploy

**Files:**
- Modify: `supabase/functions/chat/index.ts` (replace scaffold)
- Create: `supabase/functions/.env` (git-ignored, local secrets)
- Modify: `.gitignore` (add `supabase/functions/.env`)

**Interfaces:**
- Consumes: `toolsFor`, `parseArgs`, `runTool` from Task 1.
- Produces HTTP contract:
  - Request: `POST /functions/v1/chat`, body `{ "message": string }`, `Authorization: Bearer <user JWT>`
  - `200 { "reply": string }`
  - `400 { "error": "bad_message" }` for empty or >1000 chars
  - `401 { "error": "unauthorized" }` for no or invalid user
  - `403 { "error": "not_admin" }` for role ≠ `admin`
  - `502 { "error": "ai_unavailable" }` for OpenRouter failure

- [ ] **Step 1: Implement `index.ts`**

- Create the client from `SUPABASE_URL`, `SUPABASE_ANON_KEY` and the request's `Authorization` header.
- `sb.auth.getUser()`, then 401 if no user. Look up the role with `sb.from('<users table>').select('role').eq('email', user.email).maybeSingle()`, then 403 unless `'admin'`.
- Validate `message`, then the loop: up to 5 rounds calling OpenRouter `https://openrouter.ai/api/v1/chat/completions` with `{ model, max_tokens: 800, messages, tools: toolsFor(role) }`. For each `tool_calls` entry, run `runTool(sb, name, parseArgs(arguments), new Date())` and push a `{ role: 'tool', tool_call_id, content: JSON.stringify(result) }` message. A message without tool calls means return its content. After 5 rounds, reply `'That took too many steps. Try a simpler question.'`
- A non-OK response from OpenRouter means `console.error` the body and return 502.
- System prompt (exact):

```
You are the Campus Care admin assistant. Answer questions about facility reports, maintenance tasks, venues and staff workload. Always use the tools for any fact or number and never guess. If a tool returns nothing, say so. When asked who is behind or slacking, rank staff by overdue tasks, then by tasks still in progress, and state only the numbers without judging people. Today is {ISO date}. Keep answers short and use plain text lists.
```

- [ ] **Step 2: Serve locally against the linked project's secrets**

Write `OPENROUTER_KEY=<user's key>` into `supabase/functions/.env` (the user pastes the key). Add `supabase/functions/.env` to `.gitignore`.
Run: `supabase functions serve chat --env-file supabase/functions/.env`

- [ ] **Step 3: Deploy and set secrets** (the local stack has no real data, so verification runs against the deployed function)

Run: `supabase secrets set OPENROUTER_KEY=<key> OPENROUTER_MODEL=google/gemini-2.5-flash-lite && supabase functions deploy chat`
Expected: "Deployed Function chat".

- [ ] **Step 4: Verify the contract with curl** using an admin's and a non-admin's access token (get one by signing in through the app and printing `Supabase.instance.client.auth.currentSession!.accessToken` once, or ask the user)

```bash
curl -s -X POST https://gxuddxxqlkqkujnatpqi.supabase.co/functions/v1/chat \
  -H "Authorization: Bearer $TOKEN" -H "Content-Type: application/json" \
  -d '{"message":"how many pending reports?"}'
```

Expected: an admin token gets `200 {"reply": "...<number matching the table>..."}`. A non-admin token gets `403 {"error":"not_admin"}`. No token gets 401. `{"message":""}` gets 400.

- [ ] **Step 5: Commit**

```bash
git add supabase/functions/chat/index.ts .gitignore
git commit -m "feat: admin-only chat edge function with tool loop"
```

---

### Task 3: ChatService and ChatPanel widget

**Files:**
- Create: `lib/shared/services/chat_service.dart`
- Create: `../../../lib/admin/widgets`
- Test: `test/chat_panel_test.dart`

**Interfaces:**
- Consumes: the HTTP contract from Task 2.
- Produces:
  - `class ChatService { Future<String> send(String text); }`. It never throws. It maps a `FunctionException` with status 403 to `'The assistant is only available for admins.'`, 401 to `'Please sign in again.'`, any other status to `'AI unavailable, try again.'`, and any other exception to `'No connection. The assistant needs internet.'`
  - `class ChatPanel extends StatefulWidget { const ChatPanel({super.key, required ScrollController scrollController, Future<String> Function(String)? send}); }`. `send` defaults to `ChatService().send`.

- [ ] **Step 1: Write the failing widget tests**

```dart
import 'dart:async';

import 'package:campus_care_app/shared/widgets/chat_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget host(Future<String> Function(String) send) => MaterialApp(
      home: Scaffold(body: ChatPanel(scrollController: ScrollController(), send: send)),
    );

void main() {
  testWidgets('sends a question and shows both bubbles', (tester) async {
    await tester.pumpWidget(host((q) async => 'There are 3 overdue tasks.'));
    await tester.enterText(find.byType(TextField), 'what is overdue?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('what is overdue?'), findsOneWidget);
    expect(find.text('There are 3 overdue tasks.'), findsOneWidget);
  });

  testWidgets('empty input does not send', (tester) async {
    var calls = 0;
    await tester.pumpWidget(host((q) async { calls++; return ''; }));
    await tester.enterText(find.byType(TextField), '   ');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(calls, 0);
  });

  testWidgets('send is disabled while waiting', (tester) async {
    var calls = 0;
    final pending = Completer<String>();
    await tester.pumpWidget(host((q) { calls++; return pending.future; }));
    await tester.enterText(find.byType(TextField), 'one');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'two');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pump();
    expect(calls, 1);
    pending.complete('done');
    await tester.pumpAndSettle();
    expect(find.text('done'), findsOneWidget);
  });
}
```

- [ ] **Step 2: Run to verify they fail**

Run: `flutter test test/chat_panel_test.dart`
Expected: FAIL, `chat_panel.dart` not found.

- [ ] **Step 3: Implement `ChatService`** with the error mapping in Interfaces. Body: `{'message': text}`. Read the reply as `res.data['reply'] as String`.

- [ ] **Step 4: Implement `ChatPanel`**

- Layout, top to bottom, inside a `Material` with rounded top corners and elevation: a drag pill plus the title "Ask Campus Care AI", then a `ListView` using the given `scrollController` that shows bubbles (user on the right in primary-container colour, AI on the left in surface-container colour), then a typing indicator (`LinearProgressIndicator`) while waiting, then a row with a `TextField` (hint "Ask about reports, tasks, staff…") and an `IconButton(Icons.send)`.
- The message list is widget state only, a `List<({bool fromUser, String text})>`. Each send calls `send(text)` with that text alone.
- Trim input; ignore empty input. Disable send (`onPressed: null`) while waiting. Clear the field after sending.
- When the list is empty, show three tappable suggestion chips that send immediately: "What's overdue?", "Who has the most tasks in progress?", "How many reports are pending?"

- [ ] **Step 5: Run tests to verify they pass**

Run: `flutter test test/chat_panel_test.dart`
Expected: 3 passed.

- [ ] **Step 6: Commit**

```bash
git add lib/shared/services/chatbot_service.dart lib/shared/widgets/chat_panel.dart test/chat_panel_test.dart
git commit -m "feat: chat panel and chat service"
```

---

### Task 4: Wire the panel into the admin Dashboard and run the demo

**Files:**
- Modify: `lib/admin/screens/admin_main_page.dart` (the `build` method's `body:`)

**Interfaces:**
- Consumes: `ChatPanel` from Task 3.

- [ ] **Step 1: Change `body`** to a `Stack`: the existing `IndexedStack`, plus, only when `_index == 2` (Dashboard), a `DraggableScrollableSheet(initialChildSize: 0.09, minChildSize: 0.09, maxChildSize: 0.9, snap: true, builder: (context, c) => ChatPanel(scrollController: c))`.

- [ ] **Step 2: Run all tests**

Run: `flutter test`
Expected: all pass, including the existing `repositories_test.dart`, `sqlite_service_test.dart` and `widget_test.dart`.

- [ ] **Step 3: Manual demo check** (`flutter run`, sign in as an admin)

1. The Dashboard shows the collapsed handle at the bottom, and the other tabs don't show it.
2. Dragging up opens the panel and it snaps to full height. Dragging down snaps it closed.
3. "What's overdue?" gives a list whose count matches the overdue tasks in the Supabase table editor.
4. "Who has the most tasks in progress?" gives a ranking with numbers only.
5. Asking about something with no data ("any rework tasks?" when there are none) gives an answer saying there are none, not invented figures.
6. Airplane mode, then a question, shows "No connection. The assistant needs internet."

- [ ] **Step 4: Commit**

```bash
git add lib/admin/screens/admin_main_page.dart
git commit -m "feat: pull-up AI chat on admin dashboard"
```
