# Theming and Material 3

**Technology:** Flutter 3.47 Material library  
**Category:** core  
**Builds on:** [BuildContext & .of](04-buildcontext-inherited.md) · **Mental model:** [The tree is the dependency system](00-how-it-thinks.md#4-the-tree-is-the-dependency-system)  
**Official docs:** [Use themes to share colors and font styles](https://docs.flutter.dev/cookbook/design/themes) · [ThemeData](https://api.flutter.dev/flutter/material/ThemeData-class.html)

## In one sentence
One `ThemeData` at the top defines colours and text styles; widgets read them with `Theme.of(context)` instead of hard-coding values.

## Why it exists
Consistent design and one place to change it. Material 3 generates a whole palette (`ColorScheme`) from one seed colour, and components (cards, buttons, nav bar) pick the right roles automatically.

## How it works
- `MaterialApp(theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: ...)))`.
- Read roles like `scheme.primary`, `scheme.onSurfaceVariant`, `scheme.surfaceContainerHighest`, and text styles like `textTheme.headlineMedium`.
- Restyle a subtree with a `Theme`/`XTheme` widget that *extends* the parent via `copyWith`. A brand-new `ThemeData` there would ignore the parent.
- `WidgetStateProperty.resolveWith((states) => ...)` picks a value per interaction state (selected, pressed, disabled).
- Variants like `Card.filled` / `Card.outlined` are Material 3 named constructors.

## In this codebase
`lib/main.dart:22`
```dart
      theme: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
```
`.fromSeed` is a Dart [dot shorthand](https://dart.dev/language/dot-shorthands) for `ColorScheme.fromSeed`.

**Extending the parent theme for one widget.** `lib/admin/screens/admin_main_page.dart:52-62`
```dart
      bottomNavigationBar: NavigationBarTheme(
        data: NavigationBarTheme.of(context).copyWith(
          iconTheme: WidgetStateProperty.resolveWith(
            (states) => IconThemeData(
              size: 30,
              color: states.contains(WidgetState.selected)
                  ? Theme.of(context).colorScheme.onSecondaryContainer
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
```
Bigger nav icons, colour depending on whether the destination is selected, everything else inherited.

**Reading roles.** `../../../lib/admin/widgets`
```dart
    final scheme = Theme.of(context).colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHighest,
```

Also used in: `Theme.of` 26 times in 13 files; `Card.filled`/`Card.outlined` across dashboard, forms, upload.

## Watch out for
- **Hard-coded colours** (`Colors.black54` in `dashboard_screen.dart:161`) don't adapt to dark mode. Recognise it: `Colors.x` outside the theme setup.
- **No `darkTheme`** is set in `MaterialApp`, so the app is light-only.
- **App title** is still `'Hello World'` (`lib/main.dart:21`): shown by the OS task switcher.

## Check yourself
1. **Predict:** Change `seedColor` to `Colors.teal`. Which widgets change colour?
2. **Change it:** Replace `NavigationBarTheme.of(context).copyWith(...)` with `NavigationBarThemeData(iconTheme: ...)`. What could you lose?
3. **Transfer:** Support dark mode. What do you add?

<details><summary>Answers</summary>

1. Everything that reads the scheme: buttons, cards, nav bar, avatars, the chat gradient. Not `Colors.black54`.
2. Any other nav bar settings inherited from the app theme (indicator colour, label style, height); they reset to defaults.
3. `darkTheme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: ..., brightness: Brightness.dark))` on `MaterialApp`.
</details>
