# Promises, `async`/`await`, and `fetch`

**Technology:** JavaScript/TypeScript on Deno  
**Category:** core  
**Builds on:** [Dart Futures](../10-dart/01-futures-async-await.md) · **Mental model:** [One thread, an event loop, and Promises](00-how-it-thinks.md#1-one-thread-an-event-loop-and-promises-same-idea-as-dart)  
**Official docs:** [Using promises](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Guide/Using_promises) · [Using the Fetch API](https://developer.mozilla.org/en-US/docs/Web/API/Fetch_API/Using_Fetch)

## In one sentence
A Promise is JavaScript's Future; `fetch(url, options)` returns a Promise of a `Response`, and you must check `response.ok` yourself because HTTP errors don't reject.

## Why it exists
The function calls an external LLM over HTTP. You need to handle three outcomes: network failure, an error status (401, 429, 500), and success.

## How it works
- `await promise` gives the value or throws the rejection.
- `promise.catch(fn)` turns a rejection into a value.
- `fetch` **rejects only on network failure**. A 404 or 500 still resolves, with `res.ok === false`.
- Read the body once: `await res.json()` or `await res.text()`.

## In this codebase
`supabase/functions/chat/index.ts:40-55`, trimmed:
```ts
    const res = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: { Authorization: `Bearer ${Deno.env.get('OPENROUTER_KEY')}`, 'Content-Type': 'application/json' },
      body: JSON.stringify({
        // ...
      }),
    }).catch((e) => e as Error);

    if (res instanceof Error || !res.ok) {
      console.error(res instanceof Error ? res.message : await res.text());
      return json(502, { error: 'ai_unavailable' });
    }
```
- `.catch((e) => e as Error)` converts a network failure into a value, so `res` is `Response | Error`.
- `res instanceof Error` narrows; `!res.ok` catches HTTP errors.
- The real error goes to the logs (`console.error`), the client gets a generic 502. Good separation.

A small helper that turns Supabase's `{ data, error }` into one value, `supabase/functions/chat/tools.ts:88-91`:
```ts
async function rows(q: PromiseLike<{ data: unknown; error: { message: string } | null }>) {
  const { data, error } = await q;
  return error ? { error: error.message } : data ?? [];
}
```
supabase-js doesn't throw on query errors; it returns them. This helper makes that explicit.

## Watch out for
- **Assuming `fetch` throws on 500.** Recognise it: `await fetch(...)` followed by `res.json()` with no `res.ok` check.
- **No timeout.** A hung LLM call keeps the function running until the platform kills it. `AbortSignal.timeout(ms)` would bound it.
- **Sequential tool calls** in the loop (`for ... await runTool`) could run in parallel with `Promise.all`.

## Check yourself
1. **Predict:** OpenRouter returns 429 (rate limited). Does the `.catch` run?
2. **Transfer:** Fetch two URLs in parallel and fail if either is not ok.

<details><summary>Answers</summary>

1. No. `fetch` resolves; `!res.ok` is true, so the function logs the body and returns 502.
2. `const rs = await Promise.all([fetch(a), fetch(b)]); if (rs.some((r) => !r.ok)) throw new Error('failed');`
</details>
