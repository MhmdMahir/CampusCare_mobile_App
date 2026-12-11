# Edge Functions: invoking from Flutter, securing on the server

**Technology:** supabase_flutter 2.18.3 (functions_client 2.7.1) · Supabase Edge Functions on Deno  
**Category:** core  
**Builds on:** [Auth & sessions](02-auth-sessions.md), [RPC](06-rpc.md) · **Mental model:** [Logic goes into Edge Functions](00-how-it-thinks.md#4-logic-that-cant-be-a-query-goes-into-postgres-functions-or-edge-functions)  
**Official docs:** [Edge Functions](https://supabase.com/docs/guides/functions) · [Flutter: invoke](https://supabase.com/docs/reference/dart/functions-invoke) · [Securing Edge Functions](https://supabase.com/docs/guides/functions/auth) · [Environment variables](https://supabase.com/docs/guides/functions/secrets)

## In one sentence
An Edge Function is a small TypeScript HTTP handler hosted by Supabase; the app calls it with `functions.invoke('chat', body: ...)`, and the function re-checks who the caller is before doing anything.

## Why it exists
The AI assistant needs an LLM API key. That key can't ship in the app (anyone could extract it). The Edge Function holds the key as a server secret, calls the LLM, and runs database lookups *as the calling user* so RLS still applies.

## How it works
- Client: `invoke(name, body:)` POSTs JSON and automatically sends the session's JWT in `Authorization`.
- Server: `Deno.serve(async (req) => Response)`.
- To act as the caller, create a Supabase client with the **publishable/anon key** and forward the caller's `Authorization` header. Queries then run under RLS as that user.
- Secrets come from `Deno.env.get(...)`, set with `supabase secrets set` or the dashboard.
- Keep functions short-lived; cold starts happen.

## In this codebase
**Client.** `lib/shared/services/chatbot_service.dart:3-20`
```dart
class ChatService {
  Future<String> send(String text) async {
    try {
      final res = await Supabase.instance.client.functions.invoke(
        'chat',
        body: {'message': text},
      );
      return res.data['reply'] as String;
    } on FunctionException catch (e) {
      return switch (e.status) {
        403 => 'The assistant is only available for admins.',
        401 => 'Please sign in again.',
        _ => 'AI unavailable, try again.',
      };
    } catch (_) {
      return 'No connection. The assistant needs internet.';
    }
  }
}
```
Every outcome becomes a chat message string; the UI never sees an exception.

**Server: identify, authorise, validate.** `supabase/functions/chat/index.ts:16-31`
```ts
Deno.serve(async (req) => {
  const sb = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: req.headers.get('Authorization') ?? '' } },
    db: { schema: SCHEMA },
  });

  const { data: { user } } = await sb.auth.getUser();
  if (!user?.email) return json(401, { error: 'unauthorized' });

  const { data: me } = await sb.from('users').select('role').eq('email', user.email).maybeSingle();
  const role = (me?.role as string | undefined) ?? null;
  if (role !== 'admin') return json(403, { error: 'not_admin' });

  const body = await req.json().catch(() => ({}));
  const text = typeof body?.message === 'string' ? body.message.trim() : '';
  if (text.length < 1 || text.length > 1000) return json(400, { error: 'bad_message' });
```
1. A client built with the anon key + the caller's JWT: every query is **as the user**, under RLS. No secret key used.
2. `getUser()` verifies the JWT → 401 if missing/invalid.
3. Role check from the app's `users` table → 403 if not admin.
4. Input validation → 400.

The status codes line up with the Dart `switch` above. The LLM loop after this is covered in [LLM tool loop](../15-typescript-deno/04-llm-tool-loop.md).

## Watch out for
- **Missing secret.** If `OPENROUTER_KEY` isn't set, the request goes out with `Bearer undefined` and returns 502 ("AI unavailable"). Recognise it: `Deno.env.get(...)` with no presence check.
- **Prompt injection via data.** Report descriptions are written by students and fed to the LLM as tool results. The tools are read-only, which limits damage. Keep it that way.
- **No rate limit** per admin; each message may cost up to 5 LLM calls (`MAX_ROUNDS`).

## Check yourself
1. **Predict:** A signed-in student opens the chat and asks a question. What text appears?
2. **Change it:** Replace `SUPABASE_ANON_KEY` with the service-role key in `createClient`. What protection disappears?
3. **Transfer:** You need to send a push notification via a provider with a secret key when a report is approved. Where does that code go?

<details><summary>Answers</summary>

1. "The assistant is only available for admins." (403 → `FunctionException` → `switch`).
2. RLS. All tool queries would see every row regardless of who called, and any bug in the role check would expose everything.
3. An Edge Function (or a Postgres trigger calling one), with the provider key in function secrets, never in the app.
</details>
