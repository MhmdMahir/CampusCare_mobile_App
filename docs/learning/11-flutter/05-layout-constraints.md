# Layout: Row, Column, Expanded, and constraints

**Technology:** Flutter 3.47  
**Category:** core  
**Builds on:** [Widgets & build](01-widgets-build.md) · **Mental model:** [Constraints go down, sizes go up](00-how-it-thinks.md#5-constraints-go-down-sizes-go-up)  
**Official docs:** [Understanding constraints](https://docs.flutter.dev/ui/layout/constraints) · [Layouts in Flutter](https://docs.flutter.dev/ui/layout)

## In one sentence
Parents hand children a min/max size, children choose a size within it, parents place them; `Row`/`Column` line children up, and `Expanded` shares out leftover space.

## Why it exists
Phones vary in size. Rather than absolute pixel positions, Flutter lays things out by rules that adapt. Knowing the rule (not the widget list) is what lets you fix overflow errors.

## How it works
- **Constraints go down, sizes go up, parent sets position.** A child can't be bigger than its constraints allow.
- `Row` (horizontal) and `Column` (vertical) give children *unbounded* space along their main axis.
- `Expanded` (inside a `Row`/`Column`) forces a child to fill the remaining space, splitting it between all `Expanded` children.
- A scrolling list wants infinite height; a `Column` offers infinite height. Put one inside the other without `Expanded` and you get "unbounded height" errors.
- Overflow shows yellow-and-black stripes.
- `Padding`, `SizedBox`, `Align`, `Center`, `SafeArea` are tiny single-purpose layout widgets.

## In this codebase
**Two buttons sharing a row.** `../../../lib/admin/widgets`, trimmed:
```dart
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          spacing: 12,
          children: [
            if (secondary != null)
              Expanded(
                child: OutlinedButton(
                  // ...
                ),
              ),
            Expanded(
              child: FilledButton(
                // ...
```
With both buttons, each `Expanded` gets half the width (minus the 12 px `spacing`). With only the primary, it takes the full width. `SafeArea` keeps it clear of the phone's home bar.

**A fixed header above a scrolling list.** `lib/admin/screens/dashboard/dashboard_screen.dart:24-25`, `:48-49`, `:103-104`:
```dart
        child: Column(
          children: [
```
```dart
            Expanded(
              child: DbBuilder(
```
```dart
                    Expanded(
                      child: ListView(
```
The AI bar has its natural height; `Expanded` gives everything below it exactly the rest of the screen, and inside that, the stat grid takes its height and the `ListView` gets the remainder. That's why only the recent lists scroll (see commits `91c25bc`, `b2dd127`).

Also used in: `Expanded` 12 times in 6 files; `DetailRow` (`widgets.dart:149-166`) uses `Expanded` so long values wrap instead of overflowing.

## Watch out for
- **`ListView` directly in a `Column`.** Recognise it: "Vertical viewport was given unbounded height". Fix with `Expanded` (or `shrinkWrap`, which is slower for long lists).
- **Long text in a `Row`** overflows unless it's in `Expanded`/`Flexible`.

## Check yourself
1. **Predict:** Remove the outer `Expanded` around `DbBuilder` in the dashboard. What error appears?
2. **Change it:** In `BottomActions`, replace both `Expanded`s with plain buttons. How do they size?
3. **Transfer:** A chat screen: header, messages list, input bar at the bottom. Which widgets?

<details><summary>Answers</summary>

1. The inner `Column` containing an `Expanded` and a `ListView` gets unbounded height from the outer `Column`, giving a "RenderFlex children have non-zero flex but incoming height constraints are unbounded" style error.
2. Each takes its own natural width and they bunch at the left (with 12 px between).
3. `Column(children: [header, Expanded(child: ListView(...)), inputRow])`, exactly as `../../../lib/admin/widgets` does.
</details>
