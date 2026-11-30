# Dart: concept index

**Version:** Dart 3.13.7 · Start with [How Dart thinks](00-how-it-thinks.md).

## Core (full pages)

| # | Concept | Weight in this codebase |
|---|---|---|
| 01 | [Futures, async, await](01-futures-async-await.md) | ~150 `await`s, 22 files. Every data call. |
| 02 | [Null safety](02-null-safety.md) | Every model and most screens. |
| 03 | [Classes & constructors](03-classes-constructors.md) | 7 models, every widget, 2 singletons. |
| 04 | [Enhanced enums](04-enhanced-enums.md) | 5 enums drive all statuses and roles. |
| 05 | [Records, patterns, switch](05-records-patterns.md) | `DbBuilder` loads, CSV parsing, `ImportResult`. |
| 06 | [Collection literals](06-collection-literals.md) | 42 `for (final` elements; most widget trees. |
| 07 | [Interfaces & class modifiers](07-class-modifiers-interfaces.md) | The whole repository layer. |
| 08 | [Functions as values](08-functions-closures-tearoffs.md) | Every callback, `onSubmit`, `load`, `builder`. |
| 09 | [Generics & casts](09-generics.md) | `DbBuilder<T>`, `FilteredList<T>`, every `fromMap`. |
| 10 | [Error handling](10-error-handling.md) | Login, CSV import, chat. |
| 11 | [Libraries, privacy, statics](11-libraries-privacy-statics.md) | `_` helpers, `Repos`, singletons. |

## Used in passing (one line each)

- **String interpolation** `'$id · ${r.title}'`: everywhere. [Docs](https://dart.dev/language/variables) cover basics.
- **Dot shorthands** `.fromSeed(...)`, `mainAxisAlignment: .center` (`lib/main.dart:22,48`): the type is inferred from context. Needs Dart 3.10+. [Dot shorthands](https://dart.dev/language/dot-shorthands).
- **Wildcard `_` parameters** `(context, _, _) => ...` (`dashboard_screen.dart:163`): unused params, can repeat. [Variables](https://dart.dev/language/variables).
- **Streams** `Stream<AuthState> get authStateChanges` (`supabase_auth_service.dart:38`): declared but not listened to anywhere yet. [Using streams](https://dart.dev/libraries/async/using-streams).
- **`RegExp`**: CSV id check (`account_service.dart:23`).
- **`dart:convert` `utf8.decode`**: CSV bytes to text (`account_service.dart:74`).
- **`noSuchMethod`**: lets the test fake skip methods (`test/repositories_test.dart:29`).
- **`toString` overrides** on models: debugging output only.

## Boilerplate (safe to treat as a black box for now)

- `class MyHomePage` in `lib/main.dart:31-52`: leftover from `flutter create`, unused.
- `analysis_options.yaml`: turns on the `flutter_lints` rule set.
- `.dart_tool/`, `build/`, `pubspec.lock`: generated.
