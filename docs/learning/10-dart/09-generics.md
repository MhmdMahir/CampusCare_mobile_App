# Generics and casts

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Functions as values](08-functions-closures-tearoffs.md) · **Mental model:** [Static types, checked at runtime too](00-how-it-thinks.md#4-static-types-inferred-checked-at-runtime-too)  
**Official docs:** [Generics](https://dart.dev/language/generics) · [Type system](https://dart.dev/language/type-system)

## In one sentence
A type parameter like `<T>` lets one class or function work for any type while keeping full type checking; `as` tells Dart what type an untyped value really is.

## Why it exists
`DbBuilder` should load reports on one screen and users on another. Without generics it would hand back `Object` and every screen would cast. With `DbBuilder<T>`, the `builder` receives exactly the type `load` produced.

## How it works
- Declare: `class DbBuilder<T>`, `T _bump<T>(T value)`.
- Dart usually infers `T` from arguments, so you rarely write it.
- Dart generics are **reified**: a `List<Report>` knows its element type at runtime.
- `x as String` checks at runtime and throws a `TypeError` if wrong. Data from databases and JSON arrives as `Object?`/`dynamic` and needs this.

## In this codebase
**A generic widget.** `../../../lib/admin/widgets`, trimmed:
```dart
class DbBuilder<T> extends StatefulWidget {
  const DbBuilder({
    super.key,
    required this.load,
    required this.builder,
    this.pullToRefresh = false,
  });
  final Future<T> Function() load;
  // ...
  final Widget Function(BuildContext context, T data) builder;
```
`T` links `load`'s result to `builder`'s `data`. In `lib/admin/screens/dashboard/all_reports_screen.dart:16-19`, `load: () => Repos.reports.getAll()` makes `T = List<Report>`, so `builder: (context, reports) => ...` gets a typed list with no cast.

**A generic function.** `../../../lib/admin/repositories`
```dart
T _bump<T>(T value) {
  Repos.changes.value++;
  return value;
}
```
Passes any value through unchanged, with a side effect. Used as `.then(_bump)` for every write.

**Casts from untyped rows.** `../../../lib/admin/repositories`
```dart
    final map = res as Map<String, dynamic>;
    return (
      created: map['created'] as int,
      skipped: List<String>.from(map['skipped'] as List),
    );
```
`rpc` returns `dynamic`. Each `as` asserts the server's JSON shape. `List<String>.from` builds a properly typed list from an untyped one.

Also used in: `FilteredList<T>` (`widgets.dart:302`), every `fromMap`.

## Watch out for
- **`as` moves type errors to runtime.** If the server returns `created` as a string, `as int` throws. Recognise it: `as` on anything from the network or a database.
- **`dynamic` switches off checking.** `map['x'].foo()` compiles even if `foo` doesn't exist.

## Check yourself
1. **Predict:** In `DbBuilder(load: () => Repos.users.getAll(), builder: (c, u) => ...)`, what is the type of `u`?
2. **Change it:** Replace `List<String>.from(map['skipped'] as List)` with `map['skipped'] as List<String>`. What may happen at runtime?
3. **Transfer:** Write a generic `Result<T>` that holds either a value or an error message.

<details><summary>Answers</summary>

1. `List<AppUser>`.
2. A `TypeError`: JSON decoding produces `List<dynamic>`, which is not a `List<String>` even if every item is a string.
3. `sealed class Result<T> {}` with `class Ok<T> extends Result<T> { Ok(this.value); final T value; }` and `class Err<T> extends Result<T> { Err(this.message); final String message; }`.
</details>
