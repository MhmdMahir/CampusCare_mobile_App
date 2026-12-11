# FutureBuilder and this app's `DbBuilder`

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Futures](../10-dart/01-futures-async-await.md), [Generics](../10-dart/09-generics.md), [State lifecycle](03-state-lifecycle-mounted.md) · **Mental model:** [UI = f(state)](00-how-it-thinks.md#2-ui--fstate-change-state-then-ask-for-a-rebuild)  
**Official docs:** [FutureBuilder](https://api.flutter.dev/flutter/widgets/FutureBuilder-class.html)

## In one sentence
`FutureBuilder` shows a loading, error, or data UI depending on where a Future is; `DbBuilder` wraps it so the Future is created once and re-created whenever the database changes.

## Why it exists
`build` must be synchronous, but data comes from an async query. `FutureBuilder` bridges that: it rebuilds when the Future's state (its "snapshot") changes.

## How it works
- `FutureBuilder(future: f, builder: (context, snapshot) => ...)`.
- `snapshot.hasError` / `snapshot.hasData` / `snapshot.connectionState` tell you which UI to show.
- **Key rule from the docs:** get the Future *before* `build` (e.g. in `initState` or a field), not inside `build`, or every rebuild restarts the query.
- To reload, assign a new Future and `setState`.

## In this codebase
`../../../lib/admin/widgets`, trimmed:
```dart
class _DbBuilderState<T> extends State<DbBuilder<T>> {
  final _changes = Repos.changes;
  late Future<T> _future = widget.load();

  void _reload() => _refresh();

  Future<void> _refresh() {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    return next;
  }
  // ... initState: _changes.addListener(_reload); dispose: removeListener
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(child: Text('Could not load data: ${snap.error}'));
      }
      if (!snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final child = widget.builder(context, snap.data as T);
      // ... optional RefreshIndicator(onRefresh: _refresh, ...)
```
- `late Future<T> _future = widget.load();` runs the query once, on first `build`, and stores it. Rebuilds reuse it.
- `_refresh` starts a new query, swaps it in with `setState`, and returns it so `RefreshIndicator` can keep spinning until it's done.
- `_reload` is called by `Repos.changes` ([next page](09-repository-pattern-change-notifier.md)).
- Three UI states: error text, spinner, or the caller's `builder` with typed data.

Usage, `lib/admin/screens/manage/category_list_screen.dart:13-16`:
```dart
  Widget build(BuildContext context) => DbBuilder(
    pullToRefresh: true,
    load: () => Repos.categories.getAll(),
    builder: (context, categories) => ListView(
```

Also used in: 9 screens (dashboard, review, all reports/tasks, users, categories, venues, profile, create task).

## Watch out for
- **`!snap.hasData` means "loading" here.** If `load` legitimately returns `null` (a `Future<X?>`), `hasData` is false and the spinner never stops. Today no screen loads a nullable value (profile uses `!`), but `feedbackFor` returns `Future<ReportFeedback?>`. See [spot-check](../90-spot-check.md#null-and-error-handling).
- **Raw error text shown to users** (`${snap.error}`): fine for dev, noisy for release.
- **Reload flashes old data**, not a spinner: `FutureBuilder` keeps the last data while the new Future runs. Usually what you want.

## Check yourself
1. **Predict:** You write `FutureBuilder(future: widget.load(), ...)` directly in `build`. The user types in a search bar above it (each keystroke calls `setState`). What happens?
2. **Change it:** `_refresh` doesn't return `next`. What does the pull-to-refresh spinner do?
3. **Transfer:** You have a weather screen. Where do you create the `Future<Weather>`?

<details><summary>Answers</summary>

1. Every keystroke rebuilds and starts a new query; the list flickers to a spinner and you hammer the database.
2. The `RefreshIndicator` needs a Future to wait for; with nothing to await (type error, or an already-complete Future) it stops instantly even though data is still loading.
3. In the State: a field or `initState` (`late final _weather = api.fetch();`), never inside `build`.
</details>
