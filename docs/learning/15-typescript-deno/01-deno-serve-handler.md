# `Deno.serve`: a request handler

**Technology:** Deno (Supabase Edge Runtime)  
**Category:** core  
**Builds on:** [Edge Functions](../12-supabase/07-edge-functions.md) · **Mental model:** [A server is a function from Request to Response](00-how-it-thinks.md#3-a-server-is-a-function-from-request-to-response)  
**Official docs:** [Writing an HTTP server](https://docs.deno.com/runtime/fundamentals/http_server/) · [Environment variables](https://docs.deno.com/runtime/reference/env_variables/)

## In one sentence
`Deno.serve(async (req) => new Response(...))` registers one function that handles every incoming HTTP request.

## Why it exists
The Edge Function is a single endpoint. You need to read the request, decide, and send a response with a status code. Using the web standard `Request`/`Response` means the same code runs in browsers, Deno, and other runtimes.

## How it works
- The handler receives a `Request` and returns a `Response` (or a Promise of one).
- `req.headers.get('Authorization')`, `await req.json()` read the request.
- `new Response(body, { status, headers })` builds the reply.
- `Deno.env.get('NAME')` reads a secret (undefined if missing).
- Reading the body can fail (bad JSON, client hung up), so guard it.

## In this codebase
`supabase/functions/chat/index.ts:7-8`
```ts
const json = (status: number, body: unknown) =>
  new Response(JSON.stringify(body), { status, headers: { 'Content-Type': 'application/json' } });
```
One helper so every exit is `return json(code, {...})`.

Early returns as a checklist, `:22-31`:
```ts
  const { data: { user } } = await sb.auth.getUser();
  if (!user?.email) return json(401, { error: 'unauthorized' });

  const { data: me } = await sb.from('users').select('role').eq('email', user.email).maybeSingle();
  const role = (me?.role as string | undefined) ?? null;
  if (role !== 'admin') return json(403, { error: 'not_admin' });

  const body = await req.json().catch(() => ({}));
  const text = typeof body?.message === 'string' ? body.message.trim() : '';
  if (text.length < 1 || text.length > 1000) return json(400, { error: 'bad_message' });
```
- `const { data: { user } } = ...`: nested **destructuring** (like Dart patterns).
- `req.json().catch(() => ({}))`: bad JSON becomes `{}` instead of crashing; the next line then fails validation with 400.
- Every failure exits before any cost (LLM call) is incurred.

## Watch out for
- **`!` non-null assertions** on env vars (`Deno.env.get('SUPABASE_URL')!`): TypeScript trusts you; at runtime it may be `undefined`. Supabase sets `SUPABASE_URL`/`SUPABASE_ANON_KEY` for you; `OPENROUTER_KEY` you must set.
- **No CORS handling.** Fine for a mobile app; a browser client would need `OPTIONS` handling.

## Check yourself
1. **Predict:** The app sends a body of `"hello"` (a JSON string, not an object). Which response comes back?
2. **Transfer:** Add a `GET /health` that returns 200 without auth. Where does the check go?

<details><summary>Answers</summary>

1. 400 `bad_message` (after passing 401/403 checks): `body?.message` is undefined, so `text` is `''`.
2. At the very top of the handler: `if (req.method === 'GET' && new URL(req.url).pathname.endsWith('/health')) return json(200, { ok: true });`
</details>
