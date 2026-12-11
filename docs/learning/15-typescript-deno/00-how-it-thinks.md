# How TypeScript on Deno thinks

**Version:** Deno (Supabase Edge Runtime), `jsr:@supabase/supabase-js@2`, `jsr:@std/assert`. Exact Deno version isn't pinned in the repo.

## 1. One thread, an event loop, and Promises (same idea as Dart)

JavaScript runs one job at a time from a queue; slow work returns a **Promise**, and `await` pauses the function without blocking others ([Execution model](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Execution_model)). If you understood [Dart Futures](../10-dart/01-futures-async-await.md), you already understand this.

Where it shows up: every line with `await` in `supabase/functions/chat/index.ts`. → [03 Promises & fetch](03-promises-fetch.md)

## 2. Types exist only at compile time

TypeScript types are erased when the code runs. A `type Message = {...}` doesn't check anything at runtime; JSON from the network is whatever it is. So the code validates real values by hand (`typeof x === 'string'`) and the compiler **narrows** types after those checks ([Narrowing](https://www.typescriptlang.org/docs/handbook/2/narrowing.html)). This differs from Dart, whose types are also checked at runtime.

Where it shows up: `parseArgs`, `clampLimit`, `pick` in `supabase/functions/chat/tools.ts:47-79`. → [02 Types & narrowing](02-types-narrowing.md)

## 3. A server is a function from Request to Response

Deno uses the web platform's own `Request`/`Response`/`fetch`. An HTTP server is `Deno.serve(handler)` where `handler(req)` returns a `Response` ([Writing an HTTP server](https://docs.deno.com/runtime/fundamentals/http_server/)). No framework.

Where it shows up: `Deno.serve(async (req) => ...)` at `index.ts:16`. → [01 Deno.serve handler](01-deno-serve-handler.md)

## 4. Explicit permissions and imports by URL

Deno imports modules by specifier (`jsr:`, `npm:`, URLs), not from a `node_modules` you manage, and secrets come from `Deno.env` ([Environment variables](https://docs.deno.com/runtime/reference/env_variables/)).

Where it shows up: `import { createClient } from 'jsr:@supabase/supabase-js@2';` (`index.ts:1`). → [05 Deno tests](05-deno-test.md)
