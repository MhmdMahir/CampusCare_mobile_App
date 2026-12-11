# StatefulWidget and `setState`

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Widgets & build](01-widgets-build.md), [Functions as values](../10-dart/08-functions-closures-tearoffs.md) · **Mental model:** [UI = f(state)](00-how-it-thinks.md#2-ui--fstate-change-state-then-ask-for-a-rebuild)  
**Official docs:** [Add interactivity](https://docs.flutter.dev/ui/interactivity) · [State class](https://api.flutter.dev/flutter/widgets/State-class.html)

## In one sentence
A `StatefulWidget` pairs an immutable widget with a long-lived `State` object that holds changing data; `setState(() { ... })` changes that data and schedules a rebuild.

## Why it exists
Widgets are immutable and rebuilt constantly, so they can't hold "which tab is selected" or "is it loading". The `State` object survives rebuilds and carries that data.

## How it works
- Two classes: `MyWidget extends StatefulWidget` (config, `final` fields) and `_MyWidgetState extends State<MyWidget>` (mutable fields + `build`).
- Inside `State`, read the widget's config via `widget.x`.
- `setState(fn)` runs `fn` then marks the widget dirty. Next frame, `build` runs.
- Changing a field without `setState` updates the data but not the screen.
- Keep state as low in the tree as possible: only the subtree that needs it rebuilds.

## In this codebase
`lib/admin/screens/review/review_screen.dart:12-20` and `:38-51`, trimmed:
```dart
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _tasks = false;
```
```dart
                child: SegmentedButton<bool>(
                  // ...
                  selected: {_tasks},
                  onSelectionChanged: (s) => setState(() => _tasks = s.first),
                ),
```
`_tasks` is the only state: which segment is selected. Tapping a segment sets it inside `setState`, `build` runs, and `:55-57` shows tasks or reports accordingly.

A combined pattern used in every form, `lib/shared/screens/login_screen.dart:41-42`:
```dart
    if (email.isEmpty || _password.text.isEmpty) {
      return setState(() => _showErrors = true);
    }
```
`return setState(...)` is a short way to "set a flag, rebuild, and stop here". `_showErrors` then turns on `errorText` in the fields (`:112-114`).

Also used in: 15 `StatefulWidget`s in 13 files; `setState` 28 times in 12 files.

## Watch out for
- **`setState` after the widget is gone** throws. See [state lifecycle](03-state-lifecycle-mounted.md).
- **Doing async work inside `setState`.** The callback must be synchronous; do the `await` first, then `setState` with the result.
- **State in the wrong place.** If two sibling widgets need the same value, it must live in their common parent (or in a shared notifier).

## Check yourself
1. **Predict:** You write `_tasks = true;` in a tap handler with no `setState`. What does the user see?
2. **Change it:** Move `bool _tasks` into the `ReviewScreen` widget class as a `final` field. Why can't the toggle work any more?
3. **Transfer:** A "like" button that toggles a heart icon. Which class holds `liked`?

<details><summary>Answers</summary>

1. Nothing changes until something else triggers a rebuild; then it suddenly jumps.
2. Widget fields are `final` and the widget is recreated by its parent; there is nowhere to store a change.
3. The `State` of a `StatefulWidget` (e.g. `_LikeButtonState`), flipped inside `setState`.
</details>
