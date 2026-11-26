# Batch Account Import Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `Repos.users.insertAll` (Supabase mode) creates working logins in `auth.users` plus profiles in one transaction.

**Architecture:** One Postgres function `"zhenyu-dev-test".import_accounts(rows jsonb) returns integer`, security definer, checks `private.is_admin()`, derives email and password server-side, inserts `auth.users`, `auth.identities` and the profile row per new user. Flutter calls it with `_db.rpc(...)` from `SupabaseUserRepository.insertAll`.

**Tech Stack:** Supabase Postgres (pgcrypto 1.3 in schema `extensions`), Supabase MCP connector (`apply_migration`, `execute_sql`), Flutter with `supabase_flutter` (already installed).

**Spec:** `docs/superpowers/specs/2026-11-26-batch-accounts-design.md`

## Global Constraints

- No comments in any new or modified code, SQL or Dart (assignment rule).
- Do not run commands or edit files beyond what a step says; the user reviews each task before the next.
- Project ref `gxuddxxqlkqkujnatpqi`, schema `zhenyu-dev-test` (always double-quoted in SQL).
- Email: `<campus_id>@tarc.edu.my`, lowercased. Password: `lower(split_part(trim(name), ' ', 1)) || right(campus_id, 5)`.
- Campus ID must match `^[0-9]{5,}$`; a row that doesn't is skipped.
- Function: `security definer`, `set search_path = ''`, `revoke execute ... from public, anon`, `grant execute ... to authenticated`.
- No new Dart packages. No change to `UserRepository` interface or the Sqflite repository.

## Review Focus

1. Non-admin signed-in user calls the RPC → raises `not allowed`, nothing inserted. (Task 1 test `non_admin_rejected`)
2. Re-importing the same CSV → every row skipped, returns 0, no duplicate auth users. (Task 1 test `reimport_skips`)
3. Campus ID shorter than 5 digits, non-digits, or missing name → row skipped, other rows still created. (Task 1 test `bad_rows_skipped`)
4. Name with extra spaces or capitals (`"  TAN Mei Ling "`) → password still `tan04512`. (Task 1 test `login_password_matches`)
5. Created user can actually sign in through GoTrue (NULL token columns break this). (Task 2 Step 4)

---

### Task 1: `import_accounts` migration and SQL test

**Files:**
- Create: `supabase/migrations/20261126120000_import_accounts.sql`
- Create: `supabase/tests/import_accounts_test.sql`

**Interfaces:**
- Produces: `"zhenyu-dev-test".import_accounts(rows jsonb) returns integer` (number created). Each element of `rows`: `{"campus_id": text, "name": text, "role": text, "faculty": text|null, "department": text|null}`. `role` is one of `student`, `staff`, `maintenance`, `admin`.

- [ ] **Step 1: Write the test script** `supabase/tests/import_accounts_test.sql`

One `begin; ... rollback;` block. Set the caller with
`select set_config('request.jwt.claims', json_build_object('email', <email>, 'role', 'authenticated')::text, true);`
using an existing admin's email read from `"zhenyu-dev-test".users where role = 'admin' limit 1`. A `do $$ ... $$` block runs these checks with `assert`, raising on the first failure:

- `creates_rows`: importing `[{"campus_id":"9900001","name":"Test One","role":"student"},{"campus_id":"9900002","name":"Test Two","role":"staff","department":"IT"}]` returns `2`; `auth.users` has `9900001@tarc.edu.my` with `email_confirmed_at is not null`; `auth.identities` has a row with `provider = 'email'` for that user; profile row has `campus_id = '9900001'`, `role = 'student'`.
- `login_password_matches`: importing `{"campus_id":"9904512","name":"  TAN Mei Ling ","role":"student"}` gives an `auth.users` row where `encrypted_password = extensions.crypt('tan04512', encrypted_password)`.
- `reimport_skips`: importing the `creates_rows` payload again returns `0`, and `auth.users` still has exactly one `9900001@tarc.edu.my`.
- `bad_rows_skipped`: importing `[{"campus_id":"12ab","name":"Bad","role":"student"},{"campus_id":"9900003","name":"","role":"student"},{"campus_id":"9900004","name":"Good","role":"student"}]` returns `1`.
- `non_admin_rejected`: after setting claims to email `nobody@tarc.edu.my`, calling the function raises an exception whose message contains `not allowed`.

Last line: `rollback;`

- [ ] **Step 2: Run the test to verify it fails**

Run the script with the Supabase MCP `execute_sql` tool.
Expected: FAIL with `function "zhenyu-dev-test".import_accounts(jsonb) does not exist`.

- [ ] **Step 3: Write the migration** `supabase/migrations/20261126120000_import_accounts.sql`

`create or replace function "zhenyu-dev-test".import_accounts(rows jsonb) returns integer`, `language plpgsql`, `security definer`, `set search_path = ''`, plus the revoke/grant from Global Constraints.

Body: raise `not allowed` unless `private.is_admin()`. Loop `jsonb_array_elements(rows)`; skip when campus ID fails the regex, trimmed name is empty, or the derived email exists in `auth.users` or `"zhenyu-dev-test".users` (by `email`), or the campus ID exists in `"zhenyu-dev-test".users`. Otherwise, with `uid := gen_random_uuid()`:

- `auth.users`: `instance_id '00000000-0000-0000-0000-000000000000'`, `id uid`, `aud 'authenticated'`, `role 'authenticated'`, `email`, `encrypted_password extensions.crypt(pw, extensions.gen_salt('bf'))`, `email_confirmed_at now()`, `raw_app_meta_data {"provider":"email","providers":["email"],"role":<role>}`, `raw_user_meta_data {"name":<name>}`, `created_at`/`updated_at now()`, and `''` for `confirmation_token`, `recovery_token`, `email_change_token_new`, `email_change`.
- `auth.identities`: `id gen_random_uuid()`, `user_id uid`, `provider_id uid::text`, `provider 'email'`, `identity_data {"sub":uid::text,"email":email,"email_verified":true}`, `last_sign_in_at`/`created_at`/`updated_at now()`.
- `"zhenyu-dev-test".users`: `name` (trimmed), `email`, `role`, `campus_id`, `faculty`, `department`, `joined_at now()`; `id` left to its identity column.

Count and return the inserts.

- [ ] **Step 4: Apply the migration** with the Supabase MCP `apply_migration` tool, name `import_accounts`, query = the file's contents.
Expected: success.

- [ ] **Step 5: Run the test to verify it passes**

Run `supabase/tests/import_accounts_test.sql` with `execute_sql`.
Expected: no error. Then run `select count(*) from auth.users where email like '9900%@tarc.edu.my';` and expect `0` (rollback worked).

- [ ] **Step 6: Run the security advisor** with the Supabase MCP `get_advisors` tool, type `security`.
Expected: no new warning naming `import_accounts`.

- [ ] **Step 7: Commit**

```bash
git add supabase/migrations/20261126120000_import_accounts.sql supabase/tests/import_accounts_test.sql
git commit -m "Add import_accounts RPC for batch login creation"
```

### Task 2: Call the RPC from `SupabaseUserRepository.insertAll`

**Files:**
- Modify: `lib/shared/repositories/supabase_repositories.dart:312-325`

**Interfaces:**
- Consumes: `import_accounts(rows jsonb) returns integer` from Task 1.
- Produces: unchanged `Future<int> insertAll(List<AppUser> users)`.

- [ ] **Step 1: Replace the upsert in `insertAll`**

Keep the `users.isEmpty` early return and the `_changed()` call. Replace the upsert with
`final created = await _db.rpc('import_accounts', params: {'rows': [...]});`
mapping each `AppUser` to `{'campus_id': u.campusId, 'name': u.name, 'role': u.role.name, 'faculty': u.faculty, 'department': u.department}`, and return `created as int`.

- [ ] **Step 2: Run analysis and existing tests**

Run: `flutter analyze && flutter test`
Expected: `No issues found!` and all tests pass (`test/repositories_test.dart` runs on Sqflite, so it must be unaffected).

- [ ] **Step 3: Create one real account from the app**

Signed in as admin in Supabase mode, call `Repos.users.insertAll([AppUser(name: 'Plan Check', email: '', role: UserRole.student, campusId: '9912345')])` once (temporary button or `flutter run` debug console), and expect it to return `1`.

- [ ] **Step 4: Sign in as the new user**

Sign out, then sign in with `9912345@tarc.edu.my` / `plan12345`.
Expected: login succeeds and the profile screen shows `Plan Check`.

- [ ] **Step 5: Remove the test account** with `execute_sql`:
`delete from "zhenyu-dev-test".users where campus_id = '9912345'; delete from auth.users where email = '9912345@tarc.edu.my';`
Expected: one row deleted from each. Remove any temporary button from Step 3.

- [ ] **Step 6: Commit**

```bash
git add lib/shared/repositories/supabase_repositories.dart
git commit -m "insertAll creates Supabase logins via import_accounts"
```
