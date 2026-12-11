# Testing with `Deno.test`

**Technology:** Deno test runner, `jsr:@std/assert`  
**Category:** used in passing (one file, but a good pattern)  
**Builds on:** [Types & narrowing](02-types-narrowing.md) · **Mental model:** [Explicit permissions and imports by URL](00-how-it-thinks.md#4-explicit-permissions-and-imports-by-url)  
**Official docs:** [Testing](https://docs.deno.com/runtime/fundamentals/testing/)

## In one sentence
`Deno.test('name', () => { ... })` declares a test; `deno test` finds files ending in `_test.ts` and runs them.

## Why it exists
The pure helpers (limits, argument parsing, workload ranking) are where subtle bugs live, and they need no network. Testing them is cheap.

## How it works
- `assertEquals(actual, expected)` deep-compares.
- Keep logic in pure functions (input → output) so it's testable without mocks; that's why `tools.ts` is split from `index.ts`.

## In this codebase
`supabase/functions/chat/tools_test.ts:14-25`
```ts
Deno.test('clampLimit', () => {
  assertEquals(clampLimit(undefined), 10);
  assertEquals(clampLimit(500), 50);
  assertEquals(clampLimit(0), 1);
  assertEquals(clampLimit('abc'), 10);
});

Deno.test('parseArgs survives bad JSON', () => {
  assertEquals(parseArgs('{"status":"open"}'), { status: 'open' });
  assertEquals(parseArgs('not json'), {});
  assertEquals(parseArgs(undefined), {});
});
```
Each line is one edge case: missing, too big, too small, garbage.

Run it:
```bash
deno test supabase/functions/chat/tools_test.ts
```

## Watch out for
- **`index.ts` has no test.** The auth checks (401/403/400) are only exercised by hand.

## Check yourself
1. **Transfer:** Write a test that `isOverdue` is false for a completed task with a past due date.

<details><summary>Answers</summary>

1. `Deno.test('completed is never overdue', () => { assertEquals(isOverdue({ status: 'completed', due_date: '2020-01-01' }, new Date()), false); });`
</details>
