# How Flutter thinks

**Version:** Flutter 3.47.9 · [Architectural overview](https://docs.flutter.dev/resources/architectural-overview)

## 1. Widgets are cheap, immutable descriptions

A widget is not a thing on screen. It's a lightweight, immutable *description* of what should be on screen. Flutter turns those descriptions into long-lived elements and render objects, and paints them itself ([Building UIs](https://docs.flutter.dev/ui)). When something changes, you don't edit the screen; you describe it again and Flutter works out the minimal update.

Where it shows up: every `build` method returns a fresh tree of `const` and non-`const` widgets. `StatusTile` in `../../../lib/admin/widgets` is just fields + `build`. → [01 Widgets & build](01-widgets-build.md)

## 2. UI = f(state). Change state, then ask for a rebuild

The screen is a function of data. A `StatefulWidget`'s `State` object holds data that changes; calling `setState` marks it dirty so `build` runs again ([Add interactivity](https://docs.flutter.dev/ui/interactivity)). Change a field without `setState` and nothing on screen changes.

Where it shows up: `_loading`, `_error`, `_showErrors` in `lib/shared/screens/login_screen.dart:19-21`. Data from the database lives *outside* widgets and is pulled in by `DbBuilder`. → [02 StatefulWidget & setState](02-stateful-setstate.md), [08 FutureBuilder & DbBuilder](08-futurebuilder-dbbuilder.md)

## 3. State objects have a lifecycle

A `State` is created (`initState`), built many times, and finally `dispose`d. After `dispose` it is no longer `mounted`, and touching it is an error ([State class](https://api.flutter.dev/flutter/widgets/State-class.html)). Because async work can finish *after* the user leaves a screen, every "after await" step must check `mounted`.

Where it shows up: 16 `mounted` checks in 11 files; 27 `dispose()` methods freeing controllers. → [03 State lifecycle](03-state-lifecycle-mounted.md)

## 4. The tree is the dependency system

Everything a widget needs from "above" (theme, navigator, scaffold messenger) is found by walking up the tree from its `BuildContext`: `Theme.of(context)`, `Navigator.of(context)` ([BuildContext](https://api.flutter.dev/flutter/widgets/BuildContext-class.html)). Where a widget sits decides what it can see.

Where it shows up: `Theme.of` 26 times; `Navigator.` 19 times. → [04 BuildContext & .of](04-buildcontext-inherited.md), [07 Navigation](07-navigation.md)

## 5. Constraints go down, sizes go up

Layout is a negotiation: a parent tells each child its min/max size, the child picks a size inside that, and the parent positions it ([Understanding constraints](https://docs.flutter.dev/ui/layout/constraints)). Most "why is this overflowing / why is this infinite" errors are a child getting constraints it can't satisfy.

Where it shows up: the many `Expanded` wrappers around `ListView`s so a scrolling list inside a `Column` gets a finite height (`lib/admin/screens/dashboard/dashboard_screen.dart:48,103`). → [05 Layout](05-layout-constraints.md), [06 Scrolling](06-scrolling-slivers.md)
