# State lifecycle: `initState`, `dispose`, `mounted`

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [StatefulWidget & setState](02-stateful-setstate.md), [Futures](../10-dart/01-futures-async-await.md) · **Mental model:** [State objects have a lifecycle](00-how-it-thinks.md#3-state-objects-have-a-lifecycle)  
**Official docs:** [State class](https://api.flutter.dev/flutter/widgets/State-class.html)

## In one sentence
A `State` is born (`initState`), rebuilt (`build`), told when its widget changes (`didUpdateWidget`), and finally destroyed (`dispose`); after that it's not `mounted` and must not be touched.

## Why it exists
Some things must happen exactly once: subscribe to a notifier, create a controller. And they must be undone exactly once, or you leak memory and get callbacks into dead screens. Async code makes this sharp: a Future started on a screen can finish after the user has left.

## How it works
| Method | Runs | Use it to |
|---|---|---|
| `initState` | once, before first `build` | subscribe, start one-time work. Call `super.initState()` first |
| `build` | many times | describe UI only |
| `didUpdateWidget` | parent rebuilt with new config | react to changed `widget.x` |
| `dispose` | once, when removed | cancel, unsubscribe, `controller.dispose()`. Call `super.dispose()` last |
| `mounted` | getter | `false` after dispose. Check it after every `await` |

Calling `setState` after `dispose` is an error. For a `BuildContext` used after an `await`, check `context.mounted` (or `mounted` inside a State).

## In this codebase
**Subscribe and unsubscribe.** `../../../lib/admin/widgets`
```dart
  @override
  void initState() {
    super.initState();
    _changes.addListener(_reload);
  }

  @override
  void dispose() {
    _changes.removeListener(_reload);
    super.dispose();
  }
```
Every `DbBuilder` listens to `Repos.changes`. Without `removeListener`, a closed screen would keep reloading (and calling `setState` on a dead State) every time data changed.

**Free controllers.** `lib/shared/screens/login_screen.dart:23-28`
```dart
  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }
```

**Check `mounted` after `await`.** `lib/admin/screens/review/create_task_form_screen.dart:53-64`, trimmed:
```dart
    await Repos.tasks.createFromReport(
      // ...
    );
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
```
The write may take a second over the network. If the user already backed out, `context` is stale.

In a `StatelessWidget` (no `mounted`), use `context.mounted`: `lib/shared/screens/profile_screen.dart:36`.

Also used in: `mounted` 16 times in 11 files; `dispose()` 27 times in 8 files; `initState` in `DbBuilder` and `CsvImportResultScreen` (`csv_import_result_screen.dart:23-26`, which starts the import once).

## Watch out for
- **Missing `mounted` checks.** `login_screen.dart:58,60` call `setState` in `catch` after an `await` without one; `create_task_form_screen.dart:44` `setState`s after `await showDatePicker`. Usually harmless, but it's the pattern to spot. See [spot-check](../90-spot-check.md#lifecycle).
- **No `didUpdateWidget`.** `DbBuilder` captures `widget.load()` once. If a parent rebuilt it with a *different* `load`, it would keep showing the old data until the next change event.
- **A controller with no `dispose`.** Recognise it: `final _x = SomethingController()` in a State with no matching `dispose`.

## Check yourself
1. **Predict:** The user opens Create Task, taps Submit, then immediately presses Back. The write finishes 2 s later. What does `if (mounted)` prevent?
2. **Change it:** Delete `_changes.removeListener(_reload);`. Open and close All Reports five times, then reject a report. What happens?
3. **Transfer:** You subscribe to a `Stream` in a screen. Where do you cancel it?

<details><summary>Answers</summary>

1. Calling `Navigator.popUntil` with the context of a screen that is no longer in the tree (which would throw or pop the wrong screens).
2. Five dead `_DbBuilderState`s still get `_reload` calls; each calls `setState` after dispose, producing errors (and leaking memory).
3. Store the `StreamSubscription` in `initState`, call `.cancel()` in `dispose`.
</details>
