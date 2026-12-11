# Records, patterns, and switch expressions

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Enums](04-enhanced-enums.md) · **Mental model:** [Static types](00-how-it-thinks.md#4-static-types-inferred-checked-at-runtime-too)  
**Official docs:** [Records](https://dart.dev/language/records) · [Patterns](https://dart.dev/language/patterns) · [Branches (switch expressions)](https://dart.dev/language/branches)

## In one sentence
A record is a quick, typed bundle of values with no class needed; a pattern pulls values back out of it (or out of any object) and `switch` can match on shape.

## Why it exists
Often you need to return "a count *and* a list" or pass "a title *and* a subtitle". Writing a class for each pair is noise. Records give you a typed tuple in one expression; patterns let you unpack it in one line.

## How it works
- Positional record: `(42, 'Pending')`, type `(int, String)`, fields `.$1`, `.$2`.
- Named record: `(created: 3, skipped: [...])`, type `({int created, List<String> skipped})`.
- Records are immutable and compared by value.
- Destructuring: `final (a, b) = record;` or `for (final (a, b) in list)`.
- Switch expression: `switch (x) { pattern => value, _ => fallback }`, with optional `when` guards. The compiler checks you covered every case.

## In this codebase
**A named record as a return type.** `../../../lib/admin/repositories`
```dart
typedef ImportResult = ({int created, List<String> skipped});
```
Created at `../../../lib/admin/repositories` with `(created: created, skipped: skipped)` and read as `result.created`.

**A record of loaded data, then destructured in a loop.** `lib/admin/screens/dashboard/dashboard_screen.dart:51-56` and `:86`, trimmed:
```dart
                load: () async => (
                  stats: [
                    (
                      await Repos.reports.count(status: ReportStatus.pending),
                      'Pending reports',
                    ),
                    // ...
```
```dart
                        for (final (value, label) in data.stats)
```
`load` returns `({List<(int, String)> stats, List<Report> reports, List<Task> tasks})`. Dart infers that whole type. The `for` pattern splits each `(int, String)` into `value` and `label`.

**Destructuring several values at once.** `lib/admin/services/account_service.dart:37-41`
```dart
    final (id, name, role) = (
      cells[0],
      cells[1],
      roles[cells[2].toLowerCase()],
    );
```

**Switch expression with guards.** `lib/admin/screens/accounts/csv_preview_screen.dart:51-55`
```dart
              matches: (r, filter, _) => switch (filter) {
                _ when filter.startsWith('Valid') => r.isValid,
                _ when filter.startsWith('Errors') => !r.isValid,
                _ => true,
              },
```
`_` matches anything; `when` adds a condition. The final `_ => true` makes it exhaustive.

Matching on an int, `lib/shared/services/chatbot_service.dart:12-16`:
```dart
      return switch (e.status) {
        403 => 'The assistant is only available for admins.',
        401 => 'Please sign in again.',
        _ => 'AI unavailable, try again.',
      };
```

Also used in: `(String, String) summary` read with `.$1`/`.$2` in `reject_reason_form_screen.dart:43,82`; the chat message list `<({bool fromUser, String text})>[]` in `../../../lib/admin/widgets`.

## Watch out for
- **Positional records lose meaning.** `.$1` and `.$2` say nothing about what they hold. If a record crosses many files, name its fields or make a class.
- **A `typedef` for a record is only an alias**, not a new type; any record with the same shape fits.

## Check yourself
1. **Predict:** Are `(created: 1, skipped: <String>[])` and `(created: 1, skipped: <String>[])` equal with `==`?
2. **Change it:** In the CSV switch, delete `_ => true,`. What happens?
3. **Transfer:** Write a function that returns both a min and a max from a list without a class.

<details><summary>Answers</summary>

1. No. Records compare fields with `==`, and two different `List` objects aren't `==` even when both are empty. With equal ints/strings only, they would be equal.
2. Compile error: the switch expression is no longer exhaustive (a `String` could match none of the guarded cases).
3. `(int, int) minMax(List<int> xs) => (xs.reduce(min), xs.reduce(max));` then `final (lo, hi) = minMax(xs);`
</details>
