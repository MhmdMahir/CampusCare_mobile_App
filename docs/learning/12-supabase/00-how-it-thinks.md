# How Supabase thinks

**Version:** supabase_flutter 2.18.3 (client), hosted Supabase project, schema `zhenyu-dev-test`

## 1. It's Postgres with an automatic HTTP API

Supabase is a Postgres database plus services around it. **PostgREST** turns every table you expose into a REST endpoint, so the Dart client's `.from('reports').select().eq('status', 'pending')` is just building a URL. There is no backend server code you wrote in between ([select](https://supabase.com/docs/reference/dart/select)).

Where it shows up: all of `../../../lib/admin/repositories`. → [03 Query builder](03-query-builder.md), [04 Joins](04-joins-embedding.md)

## 2. The client is public, so the database is the security boundary

The app ships with a **publishable key**. Anyone can extract it from the APK. That's fine *only* because Postgres **Row Level Security** decides, per row, what each signed-in user may read or write. The **secret key** bypasses RLS and must never be in the app ([API keys](https://supabase.com/docs/guides/api/api-keys)).

Where it shows up: the warning comment at `lib/shared/services/supabase_auth_service.dart:10-12`. The RLS policies themselves are **not in this repo**. → [01 Client & keys](01-client-keys.md), [08 RLS](08-rls.md)

## 3. Auth gives you a JWT; every request carries it

Signing in returns a session: a short-lived access token (a JWT) and a refresh token. The client attaches the JWT to every query, so Postgres knows *who* is asking (`auth.uid()`, `auth.jwt()`), and RLS policies use that ([Sessions](https://supabase.com/docs/guides/auth/sessions)).

Where it shows up: `signInWithPassword` in `supabase_auth_service.dart:41-48`; the edge function forwards the caller's `Authorization` header (`supabase/functions/chat/index.ts:17-19`). → [02 Auth & sessions](02-auth-sessions.md)

## 4. Logic that can't be a query goes into Postgres functions or Edge Functions

Need several writes as one transaction, or access to the `auth` schema? Write a Postgres function and call it with `rpc` ([Database functions](https://supabase.com/docs/guides/database/functions)). Need to call a third-party API with a secret (an LLM)? Write an **Edge Function** in TypeScript on Deno ([Edge Functions](https://supabase.com/docs/guides/functions)).

Where it shows up: `import_accounts` (SQL) and `chat` (TypeScript). → [06 RPC](06-rpc.md), [07 Edge functions](07-edge-functions.md)
