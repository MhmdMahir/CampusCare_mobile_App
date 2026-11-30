# Functions as values: closures, tear-offs, function types

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Futures](01-futures-async-await.md) · **Mental model:** [Everything is an object](00-how-it-thinks.md#3-everything-is-an-object-data-is-described-by-classes)  
**Official docs:** [Functions](https://dart.dev/language/functions)

## In one sentence
Functions are objects: you can store them in fields, pass them as arguments, and they remember the variables around where they were written (closures).

## Why it exists
Flutter is built on callbacks: "when tapped, do this", "to load data, call this". Passing a function lets a generic widget (a button, `DbBuilder`) run *your* logic without knowing what it is.

## How it works
- Arrow syntax: `int twice(int x) => x * 2;` is shorthand for `{ return x * 2; }`.
- Anonymous function: `(r) => r.isFirst`.
- **Closure:** an anonymous function captures variables from its surroundings and keeps them alive.
- **Tear-off:** naming a method without calling it (`Repos.venues.insert`, no `()`) gives you the function itself.
- **Function type:** `Future<void> Function(String reason)` is the type of a function taking a `String` and returning a `Future<void>`.
- Local functions can be declared inside other functions.

## In this codebase
**A function stored in a field, and a closure that captures `r`.** `lib/admin/screens/review/reject_reason_form_screen.dart:30` and `:46-47`
```dart
      onSubmit = ((reason) => Repos.reports.reject(r.id, reason));
```
```dart
  /// Saves the rejection. Receives "Reason: details" (details may be empty).
  final Future<void> Function(String reason) onSubmit;
```
The form doesn't know whether it rejects a report or a task. It just calls `widget.onSubmit(...)` (`:67`). The closure remembers which report `r` it was built for.

**Tear-off picking a method at runtime.** `lib/admin/screens/manage/venue_form_screen.dart:37-48`, trimmed:
```dart
    final save = widget.venue == null
        ? Repos.venues.insert
        : Repos.venues.update;
    await save(
      Venue(
        // ...
      ),
    );
```
`save` is a `Future<void> Function(Venue)`. Same call either way.

**Optional injected function with a fallback.** `../../../lib/admin/widgets`
```dart
    final reply = await (widget.send ?? ChatService().send)(text);
```
Tests pass a fake `send` (`test/chat_panel_test.dart`); the app uses the real service's tear-off.

**Local function.** `lib/admin/screens/review/create_task_form_screen.dart:43`
```dart
    String two(int n) => n.toString().padLeft(2, '0');
```

Also used in: every `onTap: () => push(...)`, `DbBuilder(load: () => ..., builder: (context, data) => ...)`; 6 explicit `Function(` types in 3 files.

## Watch out for
- **Capturing something that changes.** A closure sees the variable, not a snapshot. If it captures a mutable field, it reads the latest value when it runs.
- **`() => f` vs `f` vs `f()`.** Passing `onTap: _save()` *calls* `_save` during build. Recognise it: parentheses on a callback argument.

## Check yourself
1. **Predict:** In `BottomActions(onPrimary: _submit)`, is `_submit` called during `build`?
2. **Change it:** Write `onPrimary: _submit()` instead. What happens?
3. **Transfer:** Write a widget parameter that lets the parent decide how to format a price.

<details><summary>Answers</summary>

1. No. It's a tear-off; it runs on tap.
2. Compile error here (a `Future<void>` isn't a `VoidCallback?`). If the types happened to match, it would run on every build, which is a classic bug.
3. `final String Function(double price) format;` used as `Text(format(item.price))`, passed as `format: (p) => 'RM ${p.toStringAsFixed(2)}'`.
</details>
