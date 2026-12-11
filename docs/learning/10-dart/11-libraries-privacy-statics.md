# Libraries, `_` privacy, `static`, getters

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Classes & constructors](03-classes-constructors.md) · **Mental model:** [A file is a library](00-how-it-thinks.md#5-a-file-is-a-library-_-means-private-to-that-file)  
**Official docs:** [Libraries & imports](https://dart.dev/language/libraries)

## In one sentence
Each `.dart` file is a library; names starting with `_` are hidden from other files; `static` members belong to the class rather than to an instance; getters look like fields but run code.

## Why it exists
You want screens to use `Repos.reports.reject(...)`, not reach into helpers like `_notifyReporter` and skip steps. File-level privacy draws that line without extra keywords.

## How it works
- `import 'package:x/y.dart';` for packages; relative `import '../models/report.dart';` inside the app.
- `_name` (top-level, field, method, class, constructor) is private to the file.
- `static` = one copy shared by the class. `static final x = ...` is created lazily on first use.
- Top-level functions and variables are allowed (no class needed).
- `get name => ...` defines a computed property.

## In this codebase
`../../../lib/admin/repositories`
```dart
const supabaseSchema = 'zhenyu-dev-test';

SupabaseQuerySchema get _db => Supabase.instance.client.schema(supabaseSchema);

void _changed() => Repos.changes.value++;

Map<String, Object?> _withoutId(Map<String, Object?> m) => {...m}..remove('id');
```
- `supabaseSchema` is public (other files may need it). `_db`, `_changed`, `_withoutId` are private helpers.
- `_db` is a **top-level getter**: each use re-runs `Supabase.instance.client.schema(...)`. Cheap, and it avoids touching `Supabase.instance` before `initialize` has run.

Static state, `lib/shared/services/supabase_auth_service.dart:16-20`:
```dart
  static bool _ready = false;

  /// True once init() connected. False in tests (main() never runs there)
  /// or while the keys above are empty, and login then skips auth.
  static bool get isConfigured => _ready;
```
Read-only from outside (`isConfigured`), writable only inside the file (`_ready`).

Also used in: `Repos` (all static), `SqliteService.instance`, top-level helpers `push`, `shortDate` in `../../../lib/admin/widgets`.

## Watch out for
- **`_` is per file, not per class.** Two classes in the same file can see each other's private members.
- **Static mutable state survives between tests.** `test/repositories_test.dart:36` resets `Repos.reports` in `tearDown` for exactly this reason.

## Check yourself
1. **Predict:** Can `lib/admin/screens/review/review_screen.dart` call `_changed()`?
2. **Change it:** Turn `_db` into `final _db = Supabase.instance.client.schema(supabaseSchema);`. When would it now run, and what could break?
3. **Transfer:** How would you keep a "current user" value that the whole app can read but only the auth service can set?

<details><summary>Answers</summary>

1. No. It's private to `supabase_repositories.dart`.
2. Top-level `final`s are lazy, so it runs once, on first use, and the result is cached. In this app that first use is still after `initialize`, so behaviour is effectively the same. The getter just makes "look it up fresh every time, cache nothing" explicit, which is the safer default for anything that depends on setup order.
3. A private static field with a public getter, as in `_ready` / `isConfigured`.
</details>
