# How Dart thinks

**Version:** Dart 3.13.7

Five ideas explain most of what Dart does in this codebase. Every Dart concept page links back to one of them.

## 1. Sound null safety

A `String` can never be `null`. Only a `String?` can. The compiler tracks this and refuses to let you call `.length` on something that might be null until you prove it isn't ([Understanding null safety](https://dart.dev/null-safety/understanding-null-safety)). "Sound" means the guarantee holds at runtime too: if the type says non-null, it is.

Where it shows up: every model has a mix, for example `final String? room;` next to `final String title;` in `lib/shared/models/report.dart:33-34`. The `?`, `!`, `??`, `?.` operators you see everywhere are tools for crossing that line. → [02 Null safety](02-null-safety.md)

## 2. One thread, an event loop, and Futures

Your Dart code runs on one thread. Slow work (a database query, an HTTP call) is started, and you get back a `Future`: a box that will hold the result later. The event loop keeps the app responsive while the box fills ([Concurrency in Dart](https://dart.dev/language/concurrency)). `async`/`await` lets you write that as straight-line code.

Where it shows up: every repository method returns `Future<...>` (`../../../lib/admin/repositories`). There are ~150 `await`s in `lib/`. → [01 Futures, async, await](01-futures-async-await.md)

## 3. Everything is an object; data is described by classes

Numbers, functions, `null`, enums: all objects. You model data with classes, and this codebase makes nearly all of them **immutable**: every field `final`, constructors `const` ([Constructors](https://dart.dev/language/constructors)). To "change" a report you build a new one or update the database and reload.

Where it shows up: `Report`, `Task`, `AppUser` etc. in `lib/shared/models/`. Functions are objects too, so they get passed around as values (`onSubmit`, `load`). → [03 Classes & constructors](03-classes-constructors.md), [08 Functions](08-functions-closures-tearoffs.md)

## 4. Static types, inferred, checked at runtime too

Dart checks types at compile time and infers most of them, so `final rows = ...` still has a precise type ([Type system](https://dart.dev/language/type-system)). Generics are *reified*: `List<Report>` knows it is a list of `Report` at runtime. But data that arrives from outside (a database row, JSON) is loosely typed, and you must cast it with `as` before Dart trusts it.

Where it shows up: every `fromMap` does `m['title'] as String` (`lib/shared/models/report.dart:63-75`). If the database hands back an `int` there, the cast throws at runtime. → [09 Generics](09-generics.md), [04 Enums](04-enhanced-enums.md)

## 5. A file is a library; `_` means private to that file

There is no `private` keyword. A name starting with `_` is visible only inside its own file ([Libraries](https://dart.dev/language/libraries)). Code is shared by `import`.

Where it shows up: `_db`, `_changed`, `_nextId` in `../../../lib/admin/repositories` are invisible to screens, which is exactly the point. → [11 Libraries, privacy, statics](11-libraries-privacy-statics.md)
