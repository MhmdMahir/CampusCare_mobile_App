# How Postgres (and SQL) thinks

**Version:** PostgreSQL docs "current" (v19 at time of writing). The Supabase project's actual Postgres version isn't recorded in the repo.

## 1. Describe the set you want, not the loop

SQL is declarative: `select ... where ...` says *what* rows you want, and the planner decides *how*. Loops exist (in PL/pgSQL) but are the exception. When you see a loop, ask whether one set-based statement would do.

Where it shows up: `import_accounts` loops over rows because each one needs several inserts into different tables and a per-row skip decision (`supabase/migrations/20261126130000_import_accounts_v2.sql:24-69`). → [01 PL/pgSQL functions](01-plpgsql-functions.md)

## 2. A function call is one transaction

A statement, including a function call through `rpc`, runs inside a transaction. If anything raises an exception, every change it made is rolled back. That's why "create auth user + identity + profile" lives in one function: all three rows or none ([Control structures](https://www.postgresql.org/docs/current/plpgsql-control-structures.html), [Errors and messages](https://www.postgresql.org/docs/current/plpgsql-errors-and-messages.html)).

Where it shows up: the whole import is atomic. Compare the Supabase *Dart* repositories, which make several separate requests and are **not** atomic. → [01 PL/pgSQL functions](01-plpgsql-functions.md)

## 3. Security is roles, privileges, and policies

Every connection runs as a **role** (`anon`, `authenticated`, `service_role`, or the function owner). `GRANT` decides which roles may touch which objects; RLS policies decide which rows. A `security definer` function temporarily runs as its *owner*, which is powerful and must be locked down ([CREATE FUNCTION](https://www.postgresql.org/docs/current/sql-createfunction.html), [GRANT](https://www.postgresql.org/docs/current/sql-grant.html)).

Where it shows up: `security definer`, `set search_path = ''`, and the `revoke`/`grant` at the end of the migration (`:5-7`, `:75-76`). → [02 Security definer](02-security-definer-search-path.md), [03 GRANT/REVOKE](03-grant-revoke.md), [RLS](../12-supabase/08-rls.md)

## 4. Schema changes are code, applied in order

The database's structure should be reproducible from files: each migration is a timestamped SQL file applied once, in order ([Supabase migrations](https://supabase.com/docs/guides/deployment/database-migrations)).

Where it shows up: `supabase/migrations/20261126120000_...` then `20261126130000_...` (v2 drops and recreates the function). → [05 Migrations & DB tests](05-migrations-and-db-tests.md)
