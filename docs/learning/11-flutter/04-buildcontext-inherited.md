# BuildContext and `.of(context)` lookups

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Widgets & build](01-widgets-build.md) · **Mental model:** [The tree is the dependency system](00-how-it-thinks.md#4-the-tree-is-the-dependency-system)  
**Official docs:** [BuildContext](https://api.flutter.dev/flutter/widgets/BuildContext-class.html) · [InheritedWidget](https://api.flutter.dev/flutter/widgets/InheritedWidget-class.html)

## In one sentence
A `BuildContext` is a widget's address in the tree; `Theme.of(context)`, `Navigator.of(context)` and friends walk *up* from that address to find the nearest provider.

## Why it exists
Passing the theme, navigator and snackbar host down through every constructor would be unbearable. Instead, ancestors such as `MaterialApp` and `Scaffold` publish them (via `InheritedWidget`), and any descendant can look them up. Widgets that read an `InheritedWidget` this way also rebuild when it changes.

## How it works
- `X.of(context)` finds the nearest `X` *above* `context`. A context belongs to the widget whose `build` received it.
- If you look up from a context that is *above* the provider (e.g. the `context` of the same `build` that creates a `Theme`), you won't find it.
- A context can go stale after an `await` (the widget may be gone). Capture what you need first, or check `mounted`.

## In this codebase
**Theme lookup.** `lib/shared/screens/login_screen.dart:89`
```dart
    final text = Theme.of(context).textTheme;
```
`MaterialApp` (in `lib/main.dart:20-22`) installed the theme; any screen below can read it.

**Capture before the gap.** `lib/shared/screens/login_screen.dart:66-77`, trimmed:
```dart
  Future<void> _forgotPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    // ...
    try {
      await _auth.sendPasswordReset(_email.text);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent to your email.'),
        ),
      );
```
`ScaffoldMessenger.of(context)` is looked up *before* the `await`. After it, `context` might be invalid, but `messenger` is a plain object reference and still works. This is the recommended pattern.

**Choosing which navigator.** `lib/shared/screens/profile_screen.dart:36-41`
```dart
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
```
`rootNavigator: true` skips any nested navigator and uses the app's top-level one, so logout clears *everything*.

Also used in: `Theme.of` 26 times in 13 files; `NavigationBarTheme.of(context).copyWith(...)` in `lib/admin/screens/admin_main_page.dart:53`.

## Watch out for
- **`context` after `await`.** Recognise it: any `X.of(context)` or `Navigator...(context)` below an `await` without a `mounted` check.
- **Wrong context.** `Scaffold.of(context)` from the same `build` that creates the `Scaffold` fails. Use a `Builder` or a child widget.

## Check yourself
1. **Predict:** In `_forgotPassword`, if you moved `ScaffoldMessenger.of(context)` to after the `await`, when could it fail?
2. **Change it:** Remove `rootNavigator: true`. In this app, does logout still work? Why?
3. **Transfer:** A deeply nested widget needs the current locale. How does it get it without constructor parameters?

<details><summary>Answers</summary>

1. If the login screen was disposed while the request was in flight, the context is no longer in the tree and the lookup throws (the analyser's `use_build_context_synchronously` lint warns about this).
2. Yes, because there is only one navigator here (`MaterialApp`'s). The flag only matters with nested navigators.
3. `Localizations.localeOf(context)`: an `.of` lookup up the tree.
</details>
