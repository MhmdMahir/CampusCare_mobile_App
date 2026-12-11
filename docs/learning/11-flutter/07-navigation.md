# Navigation: push, pop, replace, dialogs that return values

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [BuildContext](04-buildcontext-inherited.md), [Futures](../10-dart/01-futures-async-await.md) · **Mental model:** [The tree is the dependency system](00-how-it-thinks.md#4-the-tree-is-the-dependency-system)  
**Official docs:** [Navigation and routing](https://docs.flutter.dev/ui/navigation) · [Return data from a screen](https://docs.flutter.dev/cookbook/navigation/returning-data)

## In one sentence
`Navigator` keeps a stack of screens (routes): `push` adds one, `pop` removes it, and `push` returns a Future that completes with whatever the screen popped.

## Why it exists
Mobile apps are stacks: list → detail → form → back. The navigator manages that stack, the back gesture, and the page transition.

## How it works
| Call | Stack effect |
|---|---|
| `Navigator.push(context, route)` | add on top; returns `Future<T?>` |
| `Navigator.pop(context, value)` | remove top; completes that Future with `value` |
| `pushReplacement` | swap top for a new route |
| `popUntil(context, predicate)` | pop until predicate is true |
| `pushAndRemoveUntil(route, predicate)` | push, then remove everything below that fails predicate |

`MaterialPageRoute(builder: ...)` gives the platform's standard transition. Dialogs (`showDialog`) are routes too, so they also return a value via `pop`. The docs recommend plain `Navigator` for simple apps and a `Router` package like go_router for deep links/web.

## In this codebase
**One-line helper.** `../../../lib/admin/widgets`
```dart
void push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));
```
Used 18 times in 13 files, e.g. `push(context, CreateTaskFormScreen(report: report))`.

**Back to the tab root after finishing a flow.** `lib/admin/screens/review/reject_reason_form_screen.dart:68`
```dart
    if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
```
Review → Report detail → Reject form → (submit) → back to Review in one step.

**A dialog that returns a bool.** `../../../lib/admin/widgets`, trimmed:
```dart
Future<bool> confirmDelete(
  BuildContext context,
  String name,
  String body,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // ...
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;
```
Tapping outside the dialog pops with `null`; `?? false` turns that into "no".

**Replace so Back can't return.** Login → home in `lib/shared/screens/login_screen.dart:30-33` uses `pushReplacement`; CSV preview → result in `csv_preview_screen.dart:23-28` does too, so Back can't resubmit the import.

Also used in: `showGeneralDialog` with a slide transition for the chat panel (`dashboard_screen.dart:159-171`).

## Watch out for
- **Navigating after an `await`** without `mounted`. See [lifecycle](03-state-lifecycle-mounted.md).
- **Double push.** Two quick taps can push the same screen twice. Recognise it: `onTap: () => push(...)` on something that does async work first.

## Check yourself
1. **Predict:** The user taps outside the delete dialog. What does `confirmDelete` return?
2. **Change it:** In `CsvPreviewScreen`, use `push` instead of `pushReplacement`. What can the user now do from the result screen?
3. **Transfer:** A "choose a colour" screen should hand the picked colour back. Write the two key lines.

<details><summary>Answers</summary>

1. `false` (the dialog pops `null`, then `?? false`).
2. Press Back to return to the preview and tap "Confirm & create" again, re-running the import.
3. Caller: `final c = await Navigator.push<Color>(context, MaterialPageRoute(builder: (_) => const ColorPicker()));` Picker: `Navigator.pop(context, Colors.red);`
</details>
