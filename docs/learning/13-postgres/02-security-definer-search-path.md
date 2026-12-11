# `security definer` and `set search_path = ''`

**Technology:** PostgreSQL  
**Category:** core  
**Builds on:** [PL/pgSQL functions](01-plpgsql-functions.md) · **Mental model:** [Security is roles, privileges, and policies](00-how-it-thinks.md#3-security-is-roles-privileges-and-policies)  
**Official docs:** [CREATE FUNCTION](https://www.postgresql.org/docs/current/sql-createfunction.html) · [Supabase: Database functions](https://supabase.com/docs/guides/database/functions)

## In one sentence
A `security definer` function runs with its **owner's** privileges instead of the caller's; pinning `search_path` to empty stops a caller from tricking it into using their own look-alike tables or functions.

## Why it exists
An admin in the app is just the `authenticated` role, which can't write to `auth.users`. The function's owner (a privileged role) can. `security definer` lends that power for exactly the duration of this one carefully written function.

## How it works
- Default is `security invoker`: runs as the caller, RLS and grants apply normally.
- `security definer`: runs as the owner. RLS may be bypassed (owners usually bypass it). So the function **must** do its own permission check.
- `search_path` decides where unqualified names (`users`, `crypt`) are looked up. If a caller can put their own schema first, they can hijack names.
- `set search_path = ''` makes *every* name need a schema prefix: `auth.users`, `extensions.crypt`, `"zhenyu-dev-test".users`.
- New functions are executable by `PUBLIC` by default; revoke that ([GRANT/REVOKE](03-grant-revoke.md)).

## In this codebase
`supabase/migrations/20261126130000_import_accounts_v2.sql:3-7`
```sql
create function "zhenyu-dev-test".import_accounts(rows jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
```
And everything inside is fully qualified, e.g. `:50`:
```sql
      mail, extensions.crypt(pw, extensions.gen_salt('bf')), now(),
```
`extensions.crypt(..., gen_salt('bf'))` is pgcrypto's bcrypt, the same hashing GoTrue uses, so the new users can sign in normally.

The permission check that `security definer` makes mandatory is the first statement: `if not private.is_admin() then raise exception 'not allowed';` (`:20-22`).

## Watch out for
- **A definer function without its own auth check** is a privilege-escalation hole. Recognise it: `security definer` with no `is_admin()`/`auth.uid()` check near the top.
- **Unqualified names** in a definer function without a pinned `search_path`.
- **`now()`, `gen_random_uuid()`, `trim`** work without a prefix because they're in `pg_catalog`, which is always searched.

## Check yourself
1. **Predict:** Remove `security definer`. An admin runs the import. What fails first?
2. **Change it:** Remove `set search_path = ''` but keep the prefixes. Is it still safe?
3. **Transfer:** You need a function that lets a user delete *their own* account rows across three tables. Definer or invoker?

<details><summary>Answers</summary>

1. The `select 1 from auth.users ...` existence check or the `insert into auth.users`: the `authenticated` role has no privilege on the `auth` schema.
2. Mostly, since every reference is qualified today. But the next person who adds an unqualified name reintroduces the risk; the empty path makes that a hard error instead.
3. Invoker, with RLS policies that allow deleting own rows, if possible. Only use definer if a table can't be reached otherwise, and then check `auth.uid()` explicitly.
</details>
