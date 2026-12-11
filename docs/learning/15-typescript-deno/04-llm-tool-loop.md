# The LLM tool-calling loop

**Technology:** OpenRouter Chat Completions API (OpenAI-compatible), called from Deno  
**Category:** core  
**Builds on:** [Promises & fetch](03-promises-fetch.md), [Types & narrowing](02-types-narrowing.md), [Edge Functions](../12-supabase/07-edge-functions.md) · **Mental model:** [A server is a function from Request to Response](00-how-it-thinks.md#3-a-server-is-a-function-from-request-to-response)  
**Official docs:** [OpenRouter: tool calling](https://openrouter.ai/docs/features/tool-calling)

## In one sentence
You describe "tools" (functions) to the model; it replies either with an answer or with requests to call tools; your code runs them, appends the results, and asks again, until it answers.

## Why it exists
An LLM doesn't know how many reports are pending. Letting it *ask your code* (which queries the real database) means answers are grounded in data, and the system prompt tells it never to guess.

## How it works
1. Send `messages` (system + user) and the `tools` list.
2. Response has `tool_calls`? Run each, push an `assistant` message (with the calls) and one `tool` message per result (with `tool_call_id`).
3. Send again (with `tools` again). Repeat.
4. No `tool_calls`? That's the final answer.
5. Cap the rounds, or a confused model loops forever.

The model only *suggests* calls; your code decides whether and how to run them.

## In this codebase
`supabase/functions/chat/index.ts:39-68`, trimmed:
```ts
  for (let round = 0; round < MAX_ROUNDS; round++) {
    const res = await fetch('https://openrouter.ai/api/v1/chat/completions', {
      // ... model, messages, tools: toolsFor(role)
    }).catch((e) => e as Error);
    // ... 502 on failure
    const msg: Message | undefined = (await res.json())?.choices?.[0]?.message;
    if (!msg) return json(502, { error: 'ai_unavailable' });
    if (!msg.tool_calls?.length) return json(200, { reply: msg.content ?? '' });

    messages.push({ role: 'assistant', content: msg.content ?? null, tool_calls: msg.tool_calls });
    for (const call of msg.tool_calls) {
      const result = await runTool(sb, call.function.name, parseArgs(call.function.arguments), now);
      messages.push({ role: 'tool', tool_call_id: call.id, content: JSON.stringify(result) });
    }
  }

  return json(200, { reply: 'That took too many steps. Try a simpler question.' });
```
- `MAX_ROUNDS = 5` (`:5`) bounds cost.
- `runTool` (`tools.ts:93-129`) maps tool names to **read-only** Supabase queries via the *caller's* client, so RLS applies.
- Unknown tool names and errors become `{ error: ... }` results the model can read, not crashes (`tools.ts:123-128`).
- `toolsFor(role)` gives tools only to admins (`tools.ts:43-45`). A second guard after the 403 check.

Tool definitions are JSON Schema, `tools.ts:28-31`:
```ts
const tool = (name: string, description: string, properties: Record<string, unknown> = {}): Tool => ({
  type: 'function',
  function: { name, description, parameters: { type: 'object', properties } },
});
```

## Watch out for
- **Untrusted text in tool results.** Report descriptions are user-written and go straight into the model's context. Read-only tools limit what a malicious description could make it do. Keep tools read-only or add confirmation for writes.
- **Silent caps.** `staff_workload` reads at most 1,000 tasks (`tools.ts:120`); answers would be wrong beyond that. See [spot-check](../90-spot-check.md#performance).
- **Duplicated business rules.** "Overdue" is defined in TS (`isOverdue`, `tools.ts:63-65`) but nowhere in Dart; keep definitions in one place if the app starts showing overdue counts.

## Check yourself
1. **Predict:** The model asks for `count_reports` with `{"status": "closed"}`. What does `runTool` query?
2. **Change it:** Set `MAX_ROUNDS = 1`. Which questions still work?
3. **Transfer:** Add a tool `list_categories`. Which two places change?

<details><summary>Answers</summary>

1. All reports: `pick('closed', REPORT_STATUS)` returns `undefined`, so no status filter is added.
2. Only questions the model answers with no tools at all. Any tool call uses round 0, leaving no round to read the result, so you get "too many steps".
3. Add a `tool('list_categories', ...)` entry to `ADMIN_TOOLS` and a `case 'list_categories':` in `runTool`; then update the test in `tools_test.ts` that lists all tool names.
</details>
