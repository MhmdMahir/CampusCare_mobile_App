# PostgreSQL: concept index

**Version:** docs "current" (v19). Start with [How Postgres thinks](00-how-it-thinks.md).

## Core

| # | Concept | Weight |
|---|---|---|
| 01 | [PL/pgSQL functions](01-plpgsql-functions.md) | The whole `import_accounts` body. |
| 02 | [security definer & search_path](02-security-definer-search-path.md) | Why the import can write `auth.users`. |
| 03 | [GRANT / REVOKE](03-grant-revoke.md) | Who may call the function. |
| 04 | [JSONB](04-jsonb.md) | Input rows and the result object. |
| 05 | [Migrations & DB tests](05-migrations-and-db-tests.md) | `supabase/migrations`, `supabase/tests`. |

## Used in passing

- **Regex match `!~`** (`import_accounts_v2.sql:30`): [Pattern matching](https://www.postgresql.org/docs/current/functions-matching.html).
- **Arrays** `text[]`, `skipped || cid`: append to an array.
- **pgcrypto** `extensions.crypt(pw, extensions.gen_salt('bf'))`: bcrypt hashing.
- **`gen_random_uuid()`, `now()`, `split_part`, `right`, `lower`, `trim`, `coalesce`**: built-in functions.
- **`set_config('request.jwt.claims', ...)`**: how tests fake a signed-in user for `auth.jwt()`.

## Boilerplate

- `drop function` / `create function` header lines: needed whenever a signature changes.
