# Error handling: `try`, `on`, `catch`, `finally`, `throw`

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Futures](01-futures-async-await.md) · **Mental model:** [One thread, an event loop, and Futures](00-how-it-thinks.md#2-one-thread-an-event-loop-and-futures)  
**Official docs:** [Error handling](https://dart.dev/language/error-handling)

## In one sentence
Code `throw`s an exception when something goes wrong; `try` blocks catch specific types with `on X catch (e)`, and `finally` runs no matter what.

## Why it exists
Network calls fail, users type bad CSV, passwords are wrong. You need to turn those into a helpful message instead of a crash.

## How it works
- Dart exceptions are **unchecked**: nothing in a method signature says what it throws. You learn it from docs.
- `on AuthException catch (e)` catches only that type; a bare `catch (_)` catches anything.
- Order matters: the first matching clause wins, so specific types go first.
- `finally` runs after success *or* failure, good for resetting a loading spinner.
- `await` re-throws a failed Future's error at that line, so `try` around `await` works.
- `assert` checks are removed in release builds.

## In this codebase
`lib/shared/screens/login_screen.dart:54-63`
```dart
    try {
      await _auth.signIn(email: _email.text, password: _password.text);
      if (mounted) _goHome();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Can’t reach the server. Check your connection.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
```
- `AuthException` (wrong password etc.) shows Supabase's own message.
- Any other error is assumed to be a network problem.
- `finally` always turns the spinner off.

**Throwing your own error.** `lib/admin/services/account_service.dart:28-30`
```dart
  if (header.take(3).join(',') != 'id,name,role') {
    throw const FormatException('Header must be id,name,role');
  }
```
Caught and shown as a snackbar in `lib/admin/screens/accounts/upload_csv_screen.dart:35-36`.

**Fail fast on misuse.** `lib/shared/services/sqlite_service.dart:21-22`
```dart
  static SqliteService get instance =>
      _instance ?? (throw StateError('Call SqliteService.init() first'));
```
`throw` is an expression, so it fits after `??`.

Also used in: `try {` 6 times in 5 files (`chatbot_service.dart:5-19`, `csv_import_result_screen.dart:30-40`).

## Watch out for
- **Writes with no `try` at all.** `_submit` in `reject_reason_form_screen.dart:64-69` and `create_task_form_screen.dart:48-65` await a repository write with no `catch`. On a network failure the screen stays put with no message. See [spot-check](../90-spot-check.md#null-and-error-handling).
- **`catch (_)` hides the cause.** Fine for a user message, but log `e` somewhere when debugging.
- **`setState` in `catch` after an `await`** may run after the screen closed (the login `catch` blocks don't check `mounted`).

## Check yourself
1. **Predict:** If `signIn` throws an `AuthException`, which blocks run, in what order?
2. **Change it:** Swap the two `catch` clauses so `catch (_)` comes first. What changes?
3. **Transfer:** Wrap a file upload so the user sees "File too large" for one error type and "Upload failed" for all others.

<details><summary>Answers</summary>

1. The `on AuthException` block, then `finally`.
2. Every error, including `AuthException`, hits the generic "Can’t reach the server" branch; the analyser also warns the second clause is dead code.
3. `try { await upload(f); } on FileTooLargeException { show('File too large'); } catch (_) { show('Upload failed'); }`
</details>
