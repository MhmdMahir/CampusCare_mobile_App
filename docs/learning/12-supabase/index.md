# Supabase: concept index

**Version:** supabase_flutter 2.18.3 (supabase 2.16.5, postgrest 2.9.1, gotrue 2.27.3, functions_client 2.7.1); edge function uses `jsr:@supabase/supabase-js@2`. Start with [How Supabase thinks](00-how-it-thinks.md).

## Core

| # | Concept | Weight in this codebase |
|---|---|---|
| 01 | [Client & API keys](01-client-keys.md) | `supabase_auth_service.dart`; gatekeeps everything. |
| 02 | [Auth & sessions](02-auth-sessions.md) | Login, logout, restored sessions, repo swap. |
| 03 | [Query builder](03-query-builder.md) | All 6 Supabase repositories (~420 lines). |
| 04 | [Joins by embedding](04-joins-embedding.md) | Task lists (Dart + TS). |
| 06 | [RPC](06-rpc.md) | Bulk account import. |
| 07 | [Edge Functions](07-edge-functions.md) | AI chat. |
| 08 | [Row Level Security](08-rls.md) | The only thing protecting the data. Policies not in repo. |

## Used in passing

- [05 Custom schemas](05-custom-schemas.md): one constant, but every query depends on it.
- **Supabase CLI / migrations**: covered in [13-postgres/05](../13-postgres/05-migrations-and-db-tests.md).
- **Realtime, Storage**: not used. `photoPath` fields are local paths only; nothing uploads photos yet.

## Boilerplate

- None yet. If you run `supabase init`/`supabase link`, the generated `supabase/config.toml` and `supabase/.temp/` are CLI-managed.
