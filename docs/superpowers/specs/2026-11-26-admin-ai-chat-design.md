# Admin AI Chat (read-only analysis) — Design

Approved 2026-11-26.

## Intent

Demo feature for a uni assignment. The admin pulls up a chat panel from the bottom of the Dashboard
(Ryt-Bank style) and asks things like "what's overdue and who's slacking?". The AI answers from live
Supabase data using tool calling.

## Goals

- Pull-up chat panel (`DraggableScrollableSheet`) on the admin home.
- Answers questions about reports, tasks, venues, overdue work and staff workload.
- Admin only. Any other role gets "not available".

## Non-goals (for now)

- Write actions (next iteration: "approve R-0142, high priority, due Friday" with a confirm card).
- Other roles, streaming, chat memory, offline use.

## Anti-goals

- The AI inventing numbers. Every figure must come from a tool result.
- The AI judging people beyond the numbers.

## Constraints

- No comments in any code (assignment rule).
- Data lives in Supabase Postgres. SQLite is offline mode only and is not used by the AI.
- LLM: OpenRouter (paid), cheap tool-calling model, key held server-side.
- Online only.

## Approaches considered

1. Tools run in Flutter through `Repos.*`, Edge Function only relays. Reuses Dart code, but costs a round trip per tool call and lets the client shape the prompt.
2. **Tools defined and run in the Edge Function, querying Supabase directly (picked).** One request per question, server controls tools, prompt, model and limits. Cost: query logic duplicated in TypeScript and status enums copied by hand.
3. App calls OpenRouter directly. No server, but the key ships in the app.

Picked 2: cleanest for the demo, and the data is in Supabase anyway.

## Decided

- Edge Function `chat` (Deno, TypeScript) queries Supabase with the caller's JWT so RLS applies.
- Tools: `count_reports`, `list_reports`, `count_tasks`, `list_tasks`, `list_venues`, `overdue_tasks`, `staff_workload`.
- Role check server-side: user from JWT, role looked up in the users table, non-admin → 403. The app never sends its role.
- Limits: 5 tool rounds, 50 rows per list, 800 max tokens.
- Flutter: `ChatService.send(text)` is one `functions.invoke`. Panel shows bubbles, but each question goes to the AI alone (stateless).

## Builder's calls (marked)

- "Slacking" = most overdue tasks, then most tasks stuck `inProgress`, per assignee.
- Panel only shows on the Dashboard tab, so it doesn't cover lists on other tabs.
- Exact users table name and role column are verified with the Supabase connector before coding.
