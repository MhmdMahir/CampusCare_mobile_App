# App architecture: repositories + a change notifier

**Technology:** Flutter 3.47 (pattern), `ValueNotifier` from `flutter/foundation`  
**Category:** core  
**Builds on:** [Interfaces](../10-dart/07-class-modifiers-interfaces.md), [FutureBuilder & DbBuilder](08-futurebuilder-dbbuilder.md) · **Mental model:** [UI = f(state)](00-how-it-thinks.md#2-ui--fstate-change-state-then-ask-for-a-rebuild)  
**Official docs:** [Guide to app architecture](https://docs.flutter.dev/app-architecture/guide). The `ValueNotifier` API page could not be fetched at the time of writing (404 on api.flutter.dev); see the [State class](https://api.flutter.dev/flutter/widgets/State-class.html) for the listener lifecycle it relies on.

## In one sentence
Screens only talk to repository interfaces; every write bumps one shared counter (`Repos.changes`), and every `DbBuilder` listening to it reloads.

## Why it exists
Two problems, one design:
1. **Swappable data source.** SQLite before login and in tests, Supabase after. Screens mustn't care.
2. **Keeping screens fresh.** After rejecting a report on one screen, the Dashboard and Review tabs (kept alive in the background) must update.

Flutter's architecture guide recommends the same split: a UI layer (views) and a data layer (repositories and services). This app skips view-models: screens call repositories directly. That's a deliberate simplification for an app this size.

## How it works
- `ValueNotifier<T>` holds one value and calls its listeners whenever `.value` is set to something different.
- Here the value is just an `int`. Its number means nothing; incrementing it is a "something changed" broadcast.
- Listeners are added in `initState` and removed in `dispose` ([lifecycle](03-state-lifecycle-mounted.md)).
- This is a *coarse* signal: any write reloads every visible list, not just affected ones.

## In this codebase
The notifier, `../../../lib/admin/repositories`:
```dart
abstract final class Repos {
  static final changes = ValueNotifier(0);
```

Writers bump it. Supabase, `../../../lib/admin/repositories` and `:119-130` (trimmed):
```dart
void _changed() => Repos.changes.value++;
```
```dart
  Future<void> reject(String reportId, String reason) async {
    await _db
        .from('reports')
        .update({'status': ReportStatus.invalid.name, 'reject_reason': reason})
        .eq('id', reportId);
    // ... notify the reporter
    _changed();
  }
```
SQLite, `../../../lib/admin/repositories`:
```dart
  @override
  Future<void> reject(String reportId, String reason) =>
      _db.rejectReport(reportId, reason).then(_bump);
```

Readers listen: `DbBuilder.initState` → `_changes.addListener(_reload)` (`../../../lib/admin/widgets`).

The contract is tested, `test/repositories_test.dart:38-47`:
```dart
  test('every repository write fires Repos.changes', () async {
    var fired = 0;
    void listener() => fired++;
    Repos.changes.addListener(listener);
    addTearDown(() => Repos.changes.removeListener(listener));
    await Repos.reports.reject('R-0141', 'Duplicate report');
    expect(fired, 1);
    await Repos.users.insertAll([]);
    expect(fired, 2);
  });
```

## Watch out for
- **A write that forgets to bump** leaves screens stale until pull-to-refresh. Recognise it: a repository write method with no `_changed()` / `.then(_bump)`.
- **Bump before failure.** If an `await` throws, `_changed()` is skipped, which is correct, but earlier writes in the same method already happened. See [spot-check](../90-spot-check.md#data-consistency).
- **Changes made elsewhere** (another admin's phone) don't bump *this* phone's counter. Only pull-to-refresh or Supabase Realtime would catch those.
- **Scale.** Many kept-alive tabs × every write = many queries. Fine here; a reason to use finer-grained notifiers later.

## Check yourself
1. **Predict:** On the Review tab you reject a report. Which other screens reload, even though you can't see them?
2. **Change it:** Delete `_changed();` from `SupabaseReportRepository.reject`. Which test catches it, and in which mode?
3. **Transfer:** How would you make only report screens reload on report writes?

<details><summary>Answers</summary>

1. Every mounted `DbBuilder`: the Dashboard and the Account/Manage/Profile tabs (kept alive by `_KeepAlive`), plus Review itself.
2. None automatically: tests run against SQLite. The SQLite path still bumps. You'd notice only by using the app signed in. (A gap worth knowing.)
3. Separate notifiers per area (e.g. `Repos.reportChanges`, `Repos.taskChanges`) and let `DbBuilder` take which one(s) to listen to.
</details>
