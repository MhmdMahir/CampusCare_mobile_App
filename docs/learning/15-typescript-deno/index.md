# TypeScript / Deno: concept index

**Scope:** `supabase/functions/chat/` (3 files, ~245 lines). Start with [How TS/Deno thinks](00-how-it-thinks.md).

## Core

| # | Concept | Weight |
|---|---|---|
| 01 | [Deno.serve handler](01-deno-serve-handler.md) | The function's entry point and auth checks. |
| 02 | [Types & narrowing](02-types-narrowing.md) | All input validation in `tools.ts`. |
| 03 | [Promises & fetch](03-promises-fetch.md) | LLM call, Supabase queries. |
| 04 | [LLM tool loop](04-llm-tool-loop.md) | The whole point of the function. |

## Used in passing

- [05 Deno tests](05-deno-test.md): `tools_test.ts`.
- **`Map`, spread `[...by.values()]`, `.sort((a, b) => ...)`**: grouping and ranking in `workload` (`tools.ts:67-77`).
- **Template literals** `` `Bearer ${key}` ``: string interpolation.
- **`export` / `import`**: ES modules; `tools.ts` exports helpers for `index.ts` and the test.

## Boilerplate

- None. Supabase provides `SUPABASE_URL` and `SUPABASE_ANON_KEY` env vars automatically.
