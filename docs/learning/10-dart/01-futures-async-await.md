# Futures, async, await

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** nothing (start here) · **Mental model:** [One thread, an event loop, and Futures](00-how-it-thinks.md#2-one-thread-an-event-loop-and-futures)  
**Official docs:** [Asynchronous programming: futures, async, await](https://dart.dev/libraries/async/async-await)

## In one sentence
A `Future<T>` is a promise of a `T` (or an error) that arrives later; `await` pauses the current function until it arrives without freezing the app.

## Why it exists
Dart runs your code on one thread. If a database query blocked that thread for 300 ms, the UI would freeze for 300 ms. Instead, slow operations return a Future immediately and the event loop carries on drawing frames. Without `async`/`await` you would chain `.then(...)` callbacks, which gets hard to read fast.

## How it works
- Marking a function `async` makes it return a `Future`, even if you `return 5`.
- `await expr` inside it suspends the function until `expr`'s Future completes, then gives you the value. Other code runs meanwhile.
- If the Future completes with an error, `await` throws it, so normal `try/catch` works.
- Forgetting `await` gives you the Future object itself, not the value. The docs suggest the `unawaited_futures` and `discarded_futures` lints to catch this.
- `.then(f)` is the older callback style; it still appears here.

## In this codebase
`../../../lib/admin/repositories`
```dart
Future<String> _nextId(String table, String prefix) async {
  final row = await _db
      .from(table)
      .select('id')
      .order('id', ascending: false)
      .limit(1)
      .maybeSingle();
  final last = row?['id'] as String?;
  final n = last == null ? 1 : int.parse(last.substring(2)) + 1;
  return '$prefix-${n.toString().padLeft(4, '0')}';
}
```
- `Future<String> ... async`: the caller gets a Future right away; the `String` comes later.
- `await _db.from(table)...maybeSingle()`: an HTTP request to Supabase. The function pauses here; the UI keeps running.
- After the `await`, `row` is a plain value (a map or null), so the rest is ordinary synchronous code.
- `return '...'` completes the Future with that string.

The older `.then` style, `../../../lib/admin/repositories`:
```dart
  Future<void> submit(Report report) => _db.submitReport(report).then(_bump);
```
"When `submitReport` finishes, call `_bump` with its result." Same effect as `await _db.submitReport(report); _bump(null);`.

Also used in: ~150 `await`s across 22 files, e.g. `lib/main.dart:7-12` (`main` itself is `async`), `lib/admin/screens/review/create_task_form_screen.dart:53-63`.

## Watch out for
- **Sequential awaits that could run in parallel.** `lib/admin/screens/dashboard/dashboard_screen.dart:51-69` awaits six independent counts one after another. `Future.wait` would run them together. See [spot-check](../90-spot-check.md#performance).
- **Using `context` or calling `setState` after an `await`.** The screen may have closed in the meantime. See [state lifecycle](../11-flutter/03-state-lifecycle-mounted.md).
- **A dropped Future** (calling an async function without `await`) means its errors go unhandled. Recognise it: an async call on its own line with no `await`, `return`, or `unawaited(...)`.

## Check yourself
1. **Predict:** In `_nextId`, what is the type of `row` if you delete the word `await`?
2. **Change it:** `main()` in `lib/main.dart:7-12` awaits `SqliteService.init()` before `runApp`. What breaks if you remove that `await`?
3. **Transfer:** You need three independent API calls before showing a screen. How do you write it so they run at the same time?

<details><summary>Answers</summary>

1. A `Future<Map<String, dynamic>?>` (the builder itself), not the row. `row?['id']` would then fail to compile, because a Future has no `[]` operator.
2. `runApp` would run while the database is still opening. The first screen that calls `SqliteService.instance` would hit the `StateError('Call SqliteService.init() first')` at `lib/shared/services/sqlite_service.dart:22`.
3. `final (a, b, c) = await (callA(), callB(), callC()).wait;` or `await Future.wait([...])`. All three start before any await.
</details>
