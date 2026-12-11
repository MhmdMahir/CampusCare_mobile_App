# Batch Account Import Design

## Intent

The admin's CSV import should create real Supabase logins plus their profile rows in one go, all-or-nothing for the valid rows.

## Rules

- Email: `<campus_id>@tarc.edu.my`, every role.
- Password: lowercase first word of the name + last 5 digits of the campus ID. `Tan Mei Ling, 2304512` gives `tan04512`.
- Users sign in with that email and password straight away (email already confirmed).

## Approaches

1. **Postgres RPC `import_accounts(rows jsonb)`, security definer, called with `supabase.rpc`.** Picked. One transaction, no service key, no deploy step, reuses `private.is_admin()`.
2. Edge Function running the same SQL. Dropped: extra deploy and DB connection string, no gain over 1.
3. Loop `auth.admin.createUser` in an Edge Function. Dropped: one request per user, no all-or-nothing.

## Design

- Function lives in schema `zhenyu-dev-test` next to the tables, `security definer`, `set search_path = ''`, executable by `authenticated` only.
- Raises unless `private.is_admin()`.
- Skips rows whose email already exists in `auth.users` or the profile table, or whose campus ID already exists in the profile table.
- Per remaining row: insert `auth.users` (bcrypt via `extensions.crypt`, `email_confirmed_at = now()`, role in `raw_app_meta_data`, token columns `''`), insert `auth.identities`, insert `zhenyu-dev-test.users` (id from its identity column).
- `SupabaseUserRepository.insertAll` calls the RPC. Sqflite repository unchanged.

## Non-goals

- File picker and CSV parser (screens stay on stub data).
- Forcing a password change on first login.
- Changing the 8 existing users' emails.
