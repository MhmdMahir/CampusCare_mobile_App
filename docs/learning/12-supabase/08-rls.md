# Row Level Security (RLS)

**Technology:** Supabase on Postgres  
**Category:** core (the app's real security boundary)  
**Builds on:** [Client & keys](01-client-keys.md), [Auth & sessions](02-auth-sessions.md), [GRANT/REVOKE](../13-postgres/03-grant-revoke.md) · **Mental model:** [The client is public](00-how-it-thinks.md#2-the-client-is-public-so-the-database-is-the-security-boundary)  
**Official docs:** [Row Level Security (Supabase)](https://supabase.com/docs/guides/database/postgres/row-level-security) · [Row Security Policies (Postgres)](https://www.postgresql.org/docs/current/ddl-rowsecurity.html)

## In one sentence
RLS policies are rules attached to a table that Postgres adds to every query, like an invisible `WHERE`, so each user only sees and changes the rows they're allowed to.

## Why it exists
The app talks to the database directly with a public key. Without RLS, anyone with that key could `select * from users` or `update reports`. With RLS, the database itself enforces "students see their own reports; only admins approve".

## How it works
- `alter table t enable row level security;` With RLS on and **no** policies, nothing is allowed (deny by default).
- `create policy ... on t for select|insert|update|delete to authenticated using (...) with check (...)`. `using` filters existing rows; `with check` validates new/changed rows.
- Policies read the caller's identity: `auth.uid()`, `auth.jwt() ->> 'email'`, or helper functions.
- Order of checks: table **grants** first, then policies. Several permissive policies combine with OR.
- Table owners and `service_role`/secret keys bypass RLS.
- A table in an exposed schema **without** RLS is fully open to any role that has grants on it.

## In this codebase
**The policies are not in this repository.** `supabase/migrations/` contains only the two `import_accounts` migrations. Tables, grants and policies were presumably created in the Supabase dashboard. What the code *does* show:

`supabase/migrations/20261126130000_import_accounts_v2.sql:20-22`
```sql
  if not private.is_admin() then
    raise exception 'not allowed';
  end if;
```
A helper `private.is_admin()` exists in the hosted database (also not in the repo). It's likely what the table policies use too.

The SQL test sets a fake JWT to run as an admin, `supabase/tests/import_accounts_test.sql:3-10`:
```sql
select set_config(
  'request.jwt.claims',
  json_build_object(
    'email', (select email from "zhenyu-dev-test".users where role = 'admin' limit 1),
    'role', 'authenticated'
  )::text,
  true
);
```
This is how RLS-aware code is tested: impersonate a user by setting the claims `auth.jwt()` reads.

What the Dart code assumes RLS enforces (check each on the dashboard):
- Only admins can update `reports.status` / `tasks.status` to approve/reject.
- Users can read only their own notifications (`supabase_repositories.dart:404-415` filters client-side, which is **not** security).
- Only admins can read the full `users` table.

## Watch out for
- **Client-side filters are not access control.** The `.or(recipient_email...)` filter limits what *this app* asks for; a hand-crafted request could ask for all rows unless a policy blocks it.
- **Policies outside version control** can't be reviewed or reproduced. Use `supabase db diff` to pull them into a migration. See [migrations](../13-postgres/05-migrations-and-db-tests.md) and [spot-check](../90-spot-check.md#security).
- **Test the deny cases**, not only the allow cases. The docs recommend pgTAP for this.

## Check yourself
1. **Predict:** RLS is enabled on `notifications` with no policies. What does `getFor(user)` return?
2. **Change it:** Someone disables RLS on `users` "to debug". With only the publishable key, what can a stranger do?
3. **Transfer:** Write the idea of a policy: "students can read only reports where `reported_by` is their name".

<details><summary>Answers</summary>

1. An empty list (deny by default; no error, just no rows).
2. If grants exist for `anon`, read (and possibly write) every user's name, email, role and campus ID.
3. `create policy "own reports" on reports for select to authenticated using (reported_by = (select name from users where email = auth.jwt() ->> 'email'));`. Storing the reporter's **user id** instead of their name would make this simpler and safer.
</details>
