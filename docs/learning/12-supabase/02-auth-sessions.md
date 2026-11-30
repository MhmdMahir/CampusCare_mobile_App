# Auth: sign-in, sessions, sign-out

**Technology:** supabase_flutter 2.18.3 (gotrue 2.27.3)  
**Category:** core  
**Builds on:** [Client & keys](01-client-keys.md), [Error handling](../10-dart/10-error-handling.md) · **Mental model:** [Auth gives you a JWT](00-how-it-thinks.md#3-auth-gives-you-a-jwt-every-request-carries-it)  
**Official docs:** [signInWithPassword](https://supabase.com/docs/reference/dart/auth-signinwithpassword) · [User sessions](https://supabase.com/docs/guides/auth/sessions)

## In one sentence
`signInWithPassword` swaps an email and password for a session (access JWT + refresh token) that the client stores, refreshes, and attaches to every request.

## Why it exists
The database needs to know who is asking so RLS can decide what they see. A session is that identity, carried as a signed token.

## How it works
- `auth.signInWithPassword(email:, password:)` returns an `AuthResponse` with `user` and `session`; wrong credentials throw `AuthException`.
- The access token is short-lived (minutes to an hour); the client refreshes it automatically using the refresh token.
- `auth.currentUser` is the signed-in user or null.
- `auth.onAuthStateChange` is a Stream of sign-in, sign-out, token-refresh events.
- `auth.signOut()` ends the session; `resetPasswordForEmail` emails a reset link.

## In this codebase
`lib/shared/services/supabase_auth_service.dart:40-53`
```dart
  /// Throws [AuthException] with a readable message on wrong credentials.
  Future<User> signIn({required String email, required String password}) async {
    final res = await _auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );
    Repos.useSupabase();
    return res.user!;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    Repos.useSqlite();
  }
```
Signing in also flips the app's data source; signing out flips it back. The login screen catches `AuthException` and shows `e.message` (`lib/shared/screens/login_screen.dart:57-58`).

The user's *role* isn't in the auth user. It lives in the app's own `users` table, matched by email. The edge function looks it up (`supabase/functions/chat/index.ts:25-27`); RLS presumably does too via `private.is_admin()` (not in this repo).

## Watch out for
- **Any authenticated user reaches `AdminMainPage`.** The login screen doesn't check the role (`login_screen.dart:55-56`). A student who signs in gets the admin UI; only RLS stops their writes. See [spot-check](../90-spot-check.md#security).
- **Stub login.** Both fields empty skips auth entirely (`login_screen.dart:37-39`, flagged "Remove before release").
- **`authStateChanges` isn't listened to.** If a session expires or is revoked, the UI won't react until a query fails.

## Check yourself
1. **Predict:** Password wrong. Which exception type, and which line shows the message?
2. **Change it:** Move `Repos.useSupabase()` above the `await`. What goes wrong on a failed login?
3. **Transfer:** Send users to login automatically when their session ends. What do you listen to?

<details><summary>Answers</summary>

1. `AuthException`, displayed by `setState(() => _error = e.message)` at `login_screen.dart:58` (shown as the password field's `errorText`).
2. Repositories switch to Supabase even though sign-in failed. Back on the stub path, queries would hit Supabase as an anonymous user and fail or return nothing.
3. `SupabaseAuthService.instance.authStateChanges` (a Stream), react to `AuthChangeEvent.signedOut` by navigating to `LoginScreen`.
</details>
