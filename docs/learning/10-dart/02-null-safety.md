# Null safety: `?`, `!`, `??`, `?.`, `late`, `required`

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** none · **Mental model:** [Sound null safety](00-how-it-thinks.md#1-sound-null-safety)  
**Official docs:** [Understanding null safety](https://dart.dev/null-safety/understanding-null-safety) · [Variables (`late`)](https://dart.dev/language/variables)

## In one sentence
Types are non-null unless you add `?`, and a handful of operators let you move safely between "might be null" and "definitely isn't".

## Why it exists
Null crashes ("called `.length` on null") are among the most common bugs in any language. Dart makes nullability part of the type, so the compiler finds those crashes while you type instead of users finding them at runtime.

## How it works
| Syntax | Meaning |
|---|---|
| `String?` | may be null |
| `a?.b` | if `a` is null, the whole thing is null; otherwise `a.b` |
| `a ?? b` | `a` unless it is null, then `b` |
| `a!` | "trust me, not null". Throws at runtime if you're wrong |
| `if (a == null) return;` | after this line the compiler knows `a` is non-null (flow analysis) |
| `required this.x` | named parameter that must be passed |
| `late` | "I'll assign it before reading it". Reading first throws |

A nullable value only exposes what `Null` also has (`toString`, `==`, `hashCode`), so `room.length` on a `String?` doesn't compile.

## In this codebase
`lib/shared/services/supabase_auth_service.dart:32-35`
```dart
  /// The signed-in user, or null.
  User? get currentUser => isConfigured ? _auth.currentUser : null;

  bool get isSignedIn => currentUser != null;
```
`User?` says "maybe no one is signed in". Callers are forced to handle that. `isSignedIn` turns the nullable into a plain `bool`.

`lib/shared/screens/profile_screen.dart:54-56`
```dart
                load: () async => (await Repos.users.getByEmail(
                  SupabaseAuthService.instance.currentUser?.email ?? adminEmail,
                ))!,
```
Read inside-out:
- `currentUser?.email`: null if no user, else the email (`String?`).
- `?? adminEmail`: fall back to the stub admin's email. Now it is a `String`.
- `getByEmail` returns `Future<AppUser?>` (the user may not exist).
- The trailing `!` asserts the user *does* exist. If not, it throws, and `DbBuilder` shows "Could not load data". See [spot-check](../90-spot-check.md#null-and-error-handling).

`lib/shared/models/report.dart:44`
```dart
  String get location => room == null ? venue : '$venue · $room';
```
After the `room == null` check fails, Dart knows `room` is non-null in the else branch.

`late` with a lazy initialiser, `../../../lib/admin/widgets`:
```dart
  late Future<T> _future = widget.load();
```
`widget` isn't available while the field initialisers run, so `late` delays this until first read (inside `build`).

Also used in: `??` 17 lines in 12 files; `late` 9 lines in 4 files; `required` 66 lines in 26 files.

## Watch out for
- **`!` is a runtime crash waiting to happen.** Each one is a claim you must be able to justify. Recognise it: `!` after a call that returns something nullable from the network or database.
- **`late` without an initialiser** moves the null check to runtime. Use it only when you can't initialise in the constructor.

## Check yourself
1. **Predict:** `Report.room` is `String?`. Does `r.room.toUpperCase()` compile?
2. **Change it:** In `profile_screen.dart:54-56`, remove the trailing `!`. What error does the compiler give, and why?
3. **Transfer:** An API returns a user's `nickname` that may be missing. Show the type and one line that displays "Anonymous" when it's missing.

<details><summary>Answers</summary>

1. No. `room` might be null; you need `r.room?.toUpperCase()` or a null check first.
2. `ProfileScreen`'s builder uses `me.name`, `me.email`. Without `!`, `me` is `AppUser?` and those accesses fail to compile ("property can't be unconditionally accessed because the receiver can be null").
3. `final String? nickname;` then `Text(nickname ?? 'Anonymous')`.
</details>
