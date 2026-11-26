# CSV Account Import Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Admin picks a real `id,name,role` CSV, previews valid/error rows, confirms, and `import_accounts` creates the logins; plus the four deferred hardening fixes.

**Architecture:** `parseAccountsCsv` (pure Dart) turns file text into `CsvRow`s. Upload → Preview → Result screens pass data through constructors. `Repos.users.insertAll` returns `ImportResult (created, skipped)`; the Supabase version reads it from a v2 `import_accounts` that returns jsonb.

**Tech Stack:** Flutter, `supabase_flutter`, new `file_picker: ^13.4.1`, Supabase MCP (`apply_migration`, `execute_sql`, `get_advisors`).

**Spec:** this conversation's approved design (2026-11-26), summarised in Global Constraints; builds on `docs/superpowers/specs/2026-11-26-batch-accounts-design.md`.

## Global Constraints

- No comments in any new or modified code, SQL or Dart. Remove existing comments in lines you rewrite.
- CSV: header row exactly `id,name,role` (case-insensitive, trimmed); else `FormatException('Header must be id,name,role')`, nothing imported.
- Row rules: name non-empty; id matches `^[0-9]{5,}$`; role (case-insensitive) in `student|staff|maintenance|admin`; id not repeated earlier in the file. Checked in this order, first failure wins: id → `id must be 5+ digits`, name → `name is required`, role → `unknown role`, repeat → `duplicate id`.
- Email `<id>@tarc.edu.my`. Password (server side) `lower(first word of name) + last 5 digits of id`.
- Handle UTF-8 BOM, `\r\n`, blank lines, spaces around cells.
- Only new package: `file_picker`. "Download template" stays a stub.
- Project ref `gxuddxxqlkqkujnatpqi`, schema `zhenyu-dev-test`.

## Review Focus

1. Excel-saved CSV (BOM + CRLF + trailing blank line) parses cleanly. (Task 3 `excel_export_parses`)
2. User cancels the file picker → nothing changes, no crash. (Task 4 manual step)
3. A file with zero valid rows → Confirm disabled. (Task 4 widget test)
4. Network/RPC failure on confirm → failed screen with Try again, back button works. (Task 4 widget test with throwing repo)
5. Re-uploading the same CSV → result shows 0 created and lists the skipped IDs. (Task 1 `reimport_skips`, Task 2 `sqflite_skips_existing`)

---

### Task 1: `import_accounts` v2 (role check, tokens, skipped list) + test as `authenticated`

**Files:**
- Create: `supabase/migrations/20261126130000_import_accounts_v2.sql`
- Modify: `supabase/tests/import_accounts_test.sql`

**Interfaces:**
- Produces: `"zhenyu-dev-test".import_accounts(rows jsonb) returns jsonb` = `{"created": int, "skipped": [campus_id text, ...]}`. Skipped includes invalid rows (their raw `campus_id`, `''` if missing) and existing ones.

- [ ] **Step 1: Update the test.** Every `n := import_accounts(...)` becomes `res := ...` with `res jsonb`, reading `(res->>'created')::int`. Wrap each admin call in `set local role authenticated;` … `reset role;` (asserts on `auth.*` run after `reset role`). Add:
  - `role_rejected`: `[{"campus_id":"9900006","name":"X","role":"boss"}]` → created `0`, skipped `["9900006"]`.
  - `reimport_skips`: also assert `res->'skipped' = '["9900001","9900002"]'::jsonb`.
  - `anon_denied`: `set local role anon;` then calling the function raises with `sqlerrm like '%permission denied%'`; `reset role`.
- [ ] **Step 2: Run with `execute_sql`.** Expected: FAIL (`res` cast / return type mismatch or `role_rejected` assert).
- [ ] **Step 3: Write the migration.** `drop function "zhenyu-dev-test".import_accounts(jsonb);` then recreate as in `20261126120000_import_accounts.sql` with: return type `jsonb`; `skipped text[] := '{}'` appended with `cid` on every `continue` path (use an `if … then skipped := skipped || cid; continue; end if;` form); extra skip when `coalesce(r->>'role','') not in ('student','staff','maintenance','admin')`; add `email_change_token_current, phone_change, phone_change_token, reauthentication_token` = `''` to the `auth.users` insert; return `jsonb_build_object('created', created, 'skipped', to_jsonb(skipped))`. Same revoke/grant lines.
- [ ] **Step 4: Apply** via `apply_migration`, name `import_accounts_v2`. Expected: success.
- [ ] **Step 5: Run the test.** Expected: no error; then `select count(*) from auth.users where email like '99%@tarc.edu.my'` → `0`.
- [ ] **Step 6: `get_advisors` security.** Expected: only the known lint 0029 for `import_accounts` and leaked-password protection.
- [ ] **Step 7: Commit** both files: `git commit -m "import_accounts v2: role check, all token columns, skipped ids"`.

### Task 2: `ImportResult` through the repositories

**Files:**
- Modify: `lib/shared/repositories/repositories.dart:99-102`
- Modify: `lib/shared/repositories/supabase_repositories.dart:312-330`
- Modify: `lib/shared/repositories/sqlite_repositories.dart:107-108`
- Test: `test/repositories_test.dart`

**Interfaces:**
- Consumes: Task 1 jsonb shape.
- Produces: `typedef ImportResult = ({int created, List<String> skipped});` in `repositories.dart`; `Future<ImportResult> insertAll(List<AppUser> users)` on `UserRepository`. Users passed in already carry `email` and `campusId`.

- [ ] **Step 1: Failing test** `sqflite_skips_existing` in `test/repositories_test.dart`: `insertAll([AppUser(name: 'New One', email: '9900001@tarc.edu.my', role: UserRole.student, campusId: '9900001'), AppUser(name: 'Dup', email: 'admin@tarc.edu.my', role: UserRole.admin, campusId: '1000012')])` → `created == 1`, `skipped == ['1000012']`.
- [ ] **Step 2: Run** `flutter test test/repositories_test.dart`. Expected: FAIL (compile error: `created` not defined on `int`).
- [ ] **Step 3: Implement.** Sqflite: users whose `getByEmail` is non-null go to `skipped` (their `campusId ?? ''`), the rest to `_db.insertUsers`, then `_bump`. Supabase: `final res = await _db.rpc(...) as Map<String, dynamic>;` return `(created: res['created'] as int, skipped: List<String>.from(res['skipped'] as List))`.
- [ ] **Step 4: Run** `flutter analyze && flutter test`. Expected: `No issues found!`, all tests pass.
- [ ] **Step 5: Commit**: `git commit -m "insertAll returns created count and skipped ids"`.

### Task 3: `parseAccountsCsv`

**Files:**
- Modify: `lib/admin/services/account_service.dart` (currently blank)
- Test: `test/account_service_test.dart`

**Interfaces:**
- Produces:
  - `class CsvRow { const CsvRow({required this.line, required this.id, required this.name, this.user, this.error}); final int line; final String id; final String name; final AppUser? user; final String? error; bool get isValid => user != null; }`
  - `List<CsvRow> parseAccountsCsv(String text)`; `line` is the 1-based file line; `user.email` is `<id>@tarc.edu.my`.

- [ ] **Step 1: Failing tests** in `test/account_service_test.dart`:
  - `valid_rows`: `'id,name,role\n2304512,Tan Mei Ling,student\n1001088,Chong Wai Kit,Staff'` → 2 rows, both valid; row 1 `user.email == '2304512@tarc.edu.my'`, `user.role == UserRole.student`, `line == 2`; row 2 role `UserRole.staff`.
  - `excel_export_parses`: `'﻿id,name,role\r\n2304512, Tan Mei Ling ,student\r\n\r\n'` → 1 valid row, name `'Tan Mei Ling'`.
  - `row_errors`: rows `,X,student` / `12ab,X,student` / `2304513,,student` / `2304514,X,boss` / `2304512,A,student` twice → errors in order `id must be 5+ digits`, `id must be 5+ digits`, `name is required`, `unknown role`, then the second `2304512` gets `duplicate id`.
  - `bad_header`: `'name,email,role\n...'` → `throwsA(isA<FormatException>())`.
- [ ] **Step 2: Run** `flutter test test/account_service_test.dart`. Expected: FAIL (`parseAccountsCsv` not defined).
- [ ] **Step 3: Implement** in `account_service.dart` with `String.split`, `trim`, `UserRole.values.asNameMap()`, a `Set<String>` of seen valid ids, rule order from Global Constraints. Rows with fewer than 3 cells: missing cells are `''`.
- [ ] **Step 4: Run** the test. Expected: PASS.
- [ ] **Step 5: Commit**: `git commit -m "Add parseAccountsCsv with row validation"`.

### Task 4: Real file picker, preview and result screens

**Files:**
- Modify: `pubspec.yaml` (via `flutter pub add file_picker`)
- Modify: `lib/admin/screens/accounts/upload_csv_screen.dart`
- Modify: `lib/admin/screens/accounts/csv_preview_screen.dart`
- Modify: `lib/admin/screens/accounts/csv_import_result_screen.dart`
- Modify: `lib/admin/screens/accounts/create_account_screen.dart:39`
- Modify: `lib/stub/sample_data.dart:296-307` (delete `csvRows`, `selectedCsvFile`, `csvCounts`)
- Test: `test/widget_test.dart:143-165`

**Interfaces:**
- Consumes: `CsvRow`, `parseAccountsCsv` (Task 3); `ImportResult`, `Repos.users.insertAll` (Task 2).
- Produces: `CsvPreviewScreen({required List<CsvRow> rows})`, `CsvImportResultScreen({required List<AppUser> users})`.

- [ ] **Step 1: Rewrite the widget test** `confirmation errors filter + result success/failure`:
  - Preview built from `parseAccountsCsv('id,name,role\n9900001,Ravi Kumar,maintenance\n9900002,Lee Xin Yi,boss')`: shows `9900001@tarc.edu.my`, `Valid (1)`, `Errors (1)`; tapping `Errors (1)` hides `Ravi Kumar`, shows `row 3 · unknown role`.
  - Preview from a file with only error rows: the confirm button (`find.widgetWithText(FilledButton, 'Confirm & create 0 accounts')`) has `onPressed == null`.
  - Result with `[AppUser(name: 'Ravi Kumar', email: '9900001@tarc.edu.my', role: UserRole.maintenance, campusId: '9900001')]` on seeded Sqflite: after `pumpAndSettle`, shows `1 accounts created`.
  - Failure: set `Repos.users` to a `_ThrowingUsers implements UserRepository` whose `insertAll` throws; shows `Couldn’t create accounts` and `Try again`; restore `Repos.users = const SqfliteUserRepository()` in `addTearDown`.
- [ ] **Step 2: Run** `flutter test test/widget_test.dart`. Expected: FAIL (constructors take no `rows`/`users`).
- [ ] **Step 3: Add the package**: `flutter pub add file_picker`. Expected: `file_picker: ^13.4.1` in `pubspec.yaml`.
- [ ] **Step 4: Upload screen** becomes a `StatefulWidget`. Tap → `FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['csv'], withData: true)`; null result → return; else `utf8.decode(bytes)` → `parseAccountsCsv`; store file name and rows, list tile shows name and `'${rows.length} rows'`; `FormatException` → `SnackBar(content: Text(e.message))`. "Selected file" section only when a file is picked. Next disabled (`onPrimary: null`) until rows exist, then pushes `CsvPreviewScreen(rows: rows)`. Check `BottomActions` accepts a null `onPrimary`; if not, make it nullable.
- [ ] **Step 5: Preview screen**: counts from `rows`; tile title `name` or `(missing name)`; valid subtitle = email, error subtitle = `row $line · $error`; status = `user.role.label` or `Error`; filter by `isValid`; confirm disabled when no valid rows, else `pushReplacement` to `CsvImportResultScreen(users: [valid users])`.
- [ ] **Step 6: Result screen**: drop the timer and `simulateFailure`; `_start` sets loading then awaits `Repos.users.insertAll(widget.users)` in try/catch. Loading body `Creating ${users.length} accounts. Keep the app open.`; success headline `${created} accounts created`, body `Password: first name + last 5 digits of the ID.` plus, when skipped is non-empty, `\nSkipped ${n}: ${ids.join(', ')}`; failed body `$error. No accounts were created — you can try again safely.`.
- [ ] **Step 7: Format card** text `id, name, role`; delete the three stubs from `sample_data.dart`.
- [ ] **Step 8: Run** `flutter analyze && flutter test`. Expected: `No issues found!`, all tests pass.
- [ ] **Step 9: Manual check** (user, on device): pick a real CSV, cancel the picker once (no change), confirm, see created/skipped.
- [ ] **Step 10: Commit** all Task 4 files: `git commit -m "CSV import uses file picker, parser and import_accounts"`.
