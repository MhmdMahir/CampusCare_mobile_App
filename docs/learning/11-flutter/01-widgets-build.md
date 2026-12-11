# Widgets and `build`: StatelessWidget, composition, `const`

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Dart constructors](../10-dart/03-classes-constructors.md) · **Mental model:** [Widgets are cheap, immutable descriptions](00-how-it-thinks.md#1-widgets-are-cheap-immutable-descriptions)  
**Official docs:** [Building user interfaces](https://docs.flutter.dev/ui) · [Architectural overview](https://docs.flutter.dev/resources/architectural-overview)

## In one sentence
A widget is an immutable class whose `build` method returns other widgets; you make UIs by nesting small widgets inside bigger ones.

## Why it exists
Describing the whole screen as data makes UI predictable: same inputs, same output. Because widgets are cheap, Flutter can rebuild them often (up to every frame) and diff the result against what's already on screen.

## How it works
- `StatelessWidget`: all fields `final`, one `build(BuildContext)` method. No memory between builds.
- Composition, not inheritance: you build `StatusTile` out of `ListTile`, `Row`, `Text`, `Icon`, rather than subclassing `ListTile`.
- `const` widgets are created once at compile time and reused, so Flutter can skip rebuilding them.
- `build` must be fast and have no side effects (no database calls, no `setState`).
- `Key`s (the `super.key` you see everywhere) help Flutter match old and new widgets in lists.

## In this codebase
`../../../lib/admin/widgets`
```dart
class StatusTile extends StatelessWidget {
  const StatusTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    this.onTap,
  });
  final String title;
  final String subtitle;
  final String status;
  final VoidCallback? onTap; // null = no chevron

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(status, style: Theme.of(context).textTheme.labelLarge),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
    onTap: onTap,
  );
}
```
- Inputs are constructor fields; the output is the widget tree from `build`.
- It's reused for reports, tasks and CSV rows: the screen passes strings, the tile doesn't know what a `Report` is.
- `const Icon(...)` never changes, so it's built once.

The root, `lib/main.dart:14-29` (trimmed):
```dart
class MyApp extends StatelessWidget {
  const MyApp({super.key});
  // ...
  Widget build(BuildContext context) {
    return MaterialApp(
      // ...
      home: SupabaseAuthService.instance.isSignedIn
          ? const AdminMainPage()
          : const LoginScreen(),
    );
  }
}
```
The first screen is chosen by an ordinary Dart expression in `build`.

Also used in: 25 `StatelessWidget`s in 18 files. Every file in `../../../lib/admin/widgets` is a small reusable widget.

## Watch out for
- **Work inside `build`.** Starting a Future or a query in `build` re-runs it on every rebuild. See [FutureBuilder](08-futurebuilder-dbbuilder.md).
- **Huge build methods.** Split into small widgets (as here), not private `_buildX()` methods, so Flutter can rebuild parts independently.

## Check yourself
1. **Predict:** If the parent rebuilds and passes the same `title`, does `StatusTile`'s `build` run again?
2. **Change it:** Remove `const` from `const Icon(Icons.chevron_right)`. Does behaviour change?
3. **Transfer:** You need a "price tag" shown on five screens. What do you write?

<details><summary>Answers</summary>

1. Yes, usually. Stateless widgets rebuild whenever their parent rebuilds; they're cheap, and Flutter only repaints what actually changed. Only `const` instances are skipped.
2. No visible change. Flutter just creates a new `Icon` object each build instead of reusing one.
3. A `StatelessWidget` like `PriceTag(this.amount)` with a `build` returning the styled text, used everywhere.
</details>
