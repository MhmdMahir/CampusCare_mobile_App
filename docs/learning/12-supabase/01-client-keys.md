# Client initialisation and API keys

**Technology:** supabase_flutter 2.18.3  
**Category:** core  
**Builds on:** [Futures](../10-dart/01-futures-async-await.md), [Statics & privacy](../10-dart/11-libraries-privacy-statics.md) · **Mental model:** [The client is public](00-how-it-thinks.md#2-the-client-is-public-so-the-database-is-the-security-boundary)  
**Official docs:** [Flutter: Initializing](https://supabase.com/docs/reference/dart/initializing) · [API keys](https://supabase.com/docs/guides/api/api-keys)

## In one sentence
`Supabase.initialize(url, publishableKey)` runs once at startup; afterwards `Supabase.instance.client` is the shared client for database, auth and functions.

## Why it exists
One client means one session, one token refresh loop, one connection setup. Initialising before `runApp` also restores a saved session from device storage, so a returning user skips the login screen.

## How it works
- Call `await Supabase.initialize(url: ..., publishableKey: ...)` once, after `WidgetsFlutterBinding.ensureInitialized()`.
- `publishableKey` replaces the older `anonKey` (if both are passed, `publishableKey` wins).
- Publishable keys map to the Postgres `anon`/`authenticated` roles and are limited by RLS. Secret keys map to `service_role` and **bypass RLS**: backend only.
- Legacy `anon`/`service_role` keys are being deprecated (early 2027 per the docs).

## In this codebase
`lib/shared/services/supabase_auth_service.dart:10-28`, trimmed:
```dart
  // Paste from Supabase dashboard → Project Settings → API keys.
  // Publishable key only: it ships inside the app anyway, and RLS protects
  // the data. NEVER put the secret (sb_secret_ / service_role) key here.
  static const _url = 'https://gxuddxxqlkqkujnatpqi.supabase.co';
  static const _key = 'sb_publishable_4Y0ysiNXHCqLlHxnEfWZiA_zwm7pWgs';
  // ...
  static Future<void> init() async {
    if (_url.isEmpty || _key.isEmpty) return;
    await Supabase.initialize(url: _url, publishableKey: _key);
    _ready = true;
    if (instance.isSignedIn) Repos.useSupabase();
  }
```
- Called from `lib/main.dart:10` before `runApp`.
- If keys are blank, the app runs entirely on SQLite (`_ready` stays false).
- If a saved session was restored, it switches repositories to Supabase immediately.

## Watch out for
- **Keys in source control.** The publishable key being public is by design, but it means **RLS must be correct**: it's the only lock. See [RLS](08-rls.md).
- **Using `Supabase.instance` before `initialize`** asserts. Tests never call `init`, which is why `isConfigured` exists.
- **No environment separation.** Dev and prod would share these constants. Recognise it: URLs/keys as `const` instead of `--dart-define` or flavours.

## Check yourself
1. **Predict:** A user signs in, kills the app, reopens it. Which screen do they see, and which repository does `Repos.reports` hold?
2. **Change it:** Someone pastes the `sb_secret_...` key into `_key`. What can any user who unpacks the app now do?
3. **Transfer:** You start a new Flutter + Supabase app. What are your first three lines in `main`?

<details><summary>Answers</summary>

1. `AdminMainPage` (session restored, `isSignedIn` true in `lib/main.dart:24`), and `SupabaseReportRepository` (switched in `init`).
2. Read and write every row of every table, ignoring RLS, and use admin auth APIs. Rotate the key immediately.
3. `WidgetsFlutterBinding.ensureInitialized(); await Supabase.initialize(url: ..., publishableKey: ...); runApp(const App());`
</details>
