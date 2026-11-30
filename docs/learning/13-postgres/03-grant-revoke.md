# GRANT and REVOKE

**Technology:** PostgreSQL  
**Category:** core  
**Builds on:** [Security definer](02-security-definer-search-path.md) · **Mental model:** [Security is roles, privileges, and policies](00-how-it-thinks.md#3-security-is-roles-privileges-and-policies)  
**Official docs:** [GRANT](https://www.postgresql.org/docs/current/sql-grant.html) · [CREATE FUNCTION](https://www.postgresql.org/docs/current/sql-createfunction.html)

## In one sentence
`GRANT` gives a role permission on an object (select a table, execute a function); `REVOKE` takes it away.

## Why it exists
Supabase maps requests to roles: no token → `anon`, signed in → `authenticated`. Privileges are the first gate (before RLS): if a role can't `EXECUTE` a function, it can't even try.

## How it works
- `grant select, insert on table t to authenticated;`
- `grant execute on function f(argtypes) to authenticated;` (functions are identified by name **and** argument types).
- `PUBLIC` means every role. New functions are executable by `PUBLIC` by default.
- `create or replace` keeps existing grants; `drop` + `create` resets them, so grants must be repeated.
- Table grants don't cover sequences behind `serial` columns; grant those separately.

## In this codebase
`supabase/migrations/20261126130000_import_accounts_v2.sql:75-76`
```sql
revoke execute on function "zhenyu-dev-test".import_accounts(jsonb) from public, anon;
grant execute on function "zhenyu-dev-test".import_accounts(jsonb) to authenticated;
```
- Strip the default `PUBLIC` access and the `anon` role: signed-out callers can't reach it at all.
- Allow `authenticated`, and the function's own `is_admin()` check narrows that to admins.
- v2 starts with `drop function ...` (`:1`), because the return type changed from `integer` to `jsonb` and `create or replace` can't change a return type. The drop also wiped old grants, which is why they're re-issued here.

## Watch out for
- **Forgetting the revoke** after `create function`: anyone, including `anon`, can call it. Recognise it: a migration with `create function` and no `revoke ... from public`.
- **Table grants live outside this repo** (with RLS). See [RLS](../12-supabase/08-rls.md).

## Check yourself
1. **Predict:** Delete both lines and redeploy v2. Can a signed-out user call `import_accounts`?
2. **Transfer:** A reporting function should be callable only by your backend (secret key). Which role do you grant?

<details><summary>Answers</summary>

1. Yes, it would be executable via `PUBLIC`, but the `is_admin()` check would still raise "not allowed". Defence in depth lost one layer.
2. `service_role` only; revoke from `public`, `anon`, `authenticated`.
</details>
