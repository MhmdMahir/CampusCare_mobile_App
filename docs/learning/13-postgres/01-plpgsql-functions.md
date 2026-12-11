# PL/pgSQL functions: declare, loop, continue, raise

**Technology:** PostgreSQL (PL/pgSQL)  
**Category:** core  
**Builds on:** [RPC](../12-supabase/06-rpc.md) · **Mental model:** [A function call is one transaction](00-how-it-thinks.md#2-a-function-call-is-one-transaction)  
**Official docs:** [PL/pgSQL](https://www.postgresql.org/docs/current/plpgsql.html) · [Control structures](https://www.postgresql.org/docs/current/plpgsql-control-structures.html) · [Errors and messages](https://www.postgresql.org/docs/current/plpgsql-errors-and-messages.html)

## In one sentence
PL/pgSQL is Postgres's built-in procedural language: variables, `if`, loops and `raise`, wrapped around normal SQL statements, all running inside the database.

## Why it exists
Some work needs logic between statements: validate a row, skip it, insert into three tables, count. Doing that from the client would mean many round trips and no atomicity.

## How it works
- `create function name(args) returns type language plpgsql as $$ declare ... begin ... end; $$;`
- `$$ ... $$` is dollar quoting: the body is a string without needing to escape `'`.
- `declare` lists variables with types; `:=` assigns.
- `for r in select ... loop ... end loop;` iterates query results.
- `continue;` skips to the next iteration (`continue when cond;` is the short form).
- `raise exception 'msg'` aborts **and rolls back** everything the function did.
- `assert cond, 'msg'` is for catching programming bugs (can be disabled), not normal errors.

## In this codebase
`supabase/migrations/20261126130000_import_accounts_v2.sql:19-38`
```sql
begin
  if not private.is_admin() then
    raise exception 'not allowed';
  end if;

  for r in select * from jsonb_array_elements(rows) loop
    cid := trim(coalesce(r ->> 'campus_id', ''));
    nm := trim(coalesce(r ->> 'name', ''));
    rl := coalesce(r ->> 'role', '');
    mail := cid || '@tarc.edu.my';

    if cid !~ '^[0-9]{5,}$'
      or nm = ''
      or rl not in ('student', 'staff', 'maintenance', 'admin')
      or exists (select 1 from auth.users where email = mail)
      or exists (select 1 from "zhenyu-dev-test".users where email = mail or campus_id = cid)
    then
      skipped := skipped || cid;
      continue;
    end if;
```
- Guard first: non-admins get an exception before anything happens.
- Loop over each JSON element ([JSONB](04-jsonb.md)).
- `coalesce(x, '')` turns a missing field into an empty string; `trim` removes spaces; `||` concatenates.
- `!~` is "does not match regex" ([pattern matching](https://www.postgresql.org/docs/current/functions-matching.html)). Same rule as the Dart `_digits` regex in `account_service.dart:23`: validated on both sides.
- `skipped || cid` appends to a `text[]` array.

Then per valid row: generate a password, `gen_random_uuid()`, insert into `auth.users`, `auth.identities`, and the app's `users` table (`:40-68`). Finally `return jsonb_build_object(...)` (`:71`).

The SQL test uses `do $$ ... $$` (an anonymous block) and `assert` to check results (`supabase/tests/import_accounts_test.sql:12-32`).

## Watch out for
- **Writing to `auth.users` by hand** depends on Supabase's internal table layout. The test checks the token columns are empty strings (`import_accounts_test.sql:32-36`) because GoTrue breaks on nulls there. A Supabase upgrade could change this. Recognise it: inserts into another system's internal schema.
- **Predictable passwords**: first name + last 5 digits of the ID (`:40`). See [spot-check](../90-spot-check.md#security).
- **Per-row `exists` checks** are fine for hundreds of rows, slow for tens of thousands.

## Check yourself
1. **Predict:** The 3rd of 5 rows makes the `auth.users` insert fail with a constraint error. How many accounts exist afterwards?
2. **Change it:** Replace `raise exception 'not allowed'` with `return jsonb_build_object('created', 0, 'skipped', '[]'::jsonb);`. What changes for the Dart caller?
3. **Transfer:** Write the skeleton of a function that deactivates all users of a given faculty and returns how many.

<details><summary>Answers</summary>

1. Zero. The unhandled error aborts the function and rolls back rows 1 and 2 too.
2. No error any more: a non-admin gets "0 created" silently instead of a failure screen. Worse feedback, and it hides misuse.
3. `create function deactivate_faculty(f text) returns integer language plpgsql as $$ declare n integer; begin update users set active = false where faculty = f; get diagnostics n = row_count; return n; end; $$;`
</details>
