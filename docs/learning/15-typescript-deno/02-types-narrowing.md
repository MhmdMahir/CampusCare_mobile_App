# TypeScript types, `unknown`, and narrowing

**Technology:** TypeScript (Deno)  
**Category:** core  
**Builds on:** [Dart generics & casts](../10-dart/09-generics.md) (for comparison) · **Mental model:** [Types exist only at compile time](00-how-it-thinks.md#2-types-exist-only-at-compile-time)  
**Official docs:** [Everyday types](https://www.typescriptlang.org/docs/handbook/2/everyday-types.html) · [Narrowing](https://www.typescriptlang.org/docs/handbook/2/narrowing.html) · [Object types](https://www.typescriptlang.org/docs/handbook/2/objects.html) · [Optional chaining](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Operators/Optional_chaining) · [Nullish coalescing](https://developer.mozilla.org/en-US/docs/Web/JavaScript/Reference/Operators/Nullish_coalescing)

## In one sentence
You describe shapes with `type`, treat untrusted input as `unknown`, and prove what it is with runtime checks (`typeof`, `Array.isArray`) that the compiler then uses to narrow the type.

## Why it exists
The LLM returns tool arguments as a JSON *string* it made up. It might be malformed, the wrong type, or an array. Types alone can't protect you because they're erased at runtime.

## How it works
- `type X = { a: string; b?: number }`: `?` marks optional fields.
- Union types: `string | null`.
- `unknown` forces you to check before use; `any` turns checking off (avoid).
- `typeof v === 'string'`, `Array.isArray(v)`, `v instanceof Error`, `x in obj` all narrow.
- `a?.b` and `a ?? b` work like Dart's (same names, same meaning). `??` only replaces `null`/`undefined`, not `0` or `''`.
- `Record<string, unknown>` = an object with string keys and unknown values.

## In this codebase
`supabase/functions/chat/tools.ts:47-61`
```ts
export function clampLimit(n: unknown): number {
  const v = typeof n === 'number' ? n : Number(n);
  if (n === undefined || n === null || Number.isNaN(v)) return 10;
  return Math.min(50, Math.max(1, Math.trunc(v)));
}

export function parseArgs(raw: string | undefined): Record<string, unknown> {
  if (!raw) return {};
  try {
    const v = JSON.parse(raw);
    return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
  } catch {
    return {};
  }
}
```
- `clampLimit(n: unknown)`: accepts anything, always returns an int in 1..50.
- `parseArgs`: bad JSON, `null`, a number, or an array all become `{}`.

`:79`
```ts
const pick = (v: unknown, allowed: string[]) => (typeof v === 'string' && allowed.includes(v) ? v : undefined);
```
An allow-list: the LLM can only filter by real status values, never inject arbitrary filter text.

Types describing messages, `supabase/functions/chat/index.ts:13-14`:
```ts
type ToolCall = { id: string; function: { name: string; arguments?: string } };
type Message = { role: string; content: string | null; tool_calls?: ToolCall[]; tool_call_id?: string };
```

## Watch out for
- **`as` casts lie silently.** `(me?.role as string | undefined)` tells the compiler, it doesn't check. Recognise it: `as` on network data.
- **`SupabaseClient<any, any, any>`** (`tools.ts:81,93`): `any` disables type checking of query results.
- **Truthiness checks** (`if (!raw)`) also reject `''` and `0`, which is intended here but easy to get wrong elsewhere.

## Check yourself
1. **Predict:** `clampLimit('7.9')` returns?
2. **Change it:** Remove `!Array.isArray(v)` from `parseArgs`. What does `parseArgs('[1,2]')` return, and is that a problem?
3. **Transfer:** Write a check that an unknown value is `{ email: string }`.

<details><summary>Answers</summary>

1. `7`: `Number('7.9')` is 7.9, truncated to 7, inside 1..50.
2. `[1, 2]`, typed as `Record<string, unknown>`; `args.limit` would be undefined so it mostly works, but the type is now a lie.
3. `typeof v === 'object' && v !== null && 'email' in v && typeof (v as { email: unknown }).email === 'string'`.
</details>
