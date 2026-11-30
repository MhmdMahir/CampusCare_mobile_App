# Collection literals: `for`, `if`, spread `...`, null-aware `?`

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Null safety](02-null-safety.md) · **Mental model:** [Everything is an object](00-how-it-thinks.md#3-everything-is-an-object-data-is-described-by-classes)  
**Official docs:** [Collections](https://dart.dev/language/collections)

## In one sentence
Inside `[...]`, `{...}` you can write `for`, `if`, `...spread` and `?nullable` elements, so a list is built declaratively instead of with a loop and `.add()`.

## Why it exists
Flutter UIs are lists of child widgets, and many of those children are conditional or repeated. Collection elements let you describe "a header, then one tile per report, then a button if allowed" as one literal, which is easier to read than imperative building.

## How it works
| Element | Example | Adds |
|---|---|---|
| `for` | `[for (final r in rows) Report.fromMap(r)]` | one item per loop |
| `if` | `[if (onTap != null) Icon(...)]` | item only when true |
| spread | `{...m}` / `[...a, ...b]` | all items of another collection |
| null-aware element (Dart 3.8+) | `[?x]` | `x` only when not null |

## In this codebase
**`for` instead of `.map().toList()`.** `../../../lib/admin/repositories`
```dart
    return [for (final r in rows) Report.fromMap(r)];
```

**`if` inside a widget list.** `../../../lib/admin/widgets`
```dart
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(status, style: Theme.of(context).textTheme.labelLarge),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
```

**Spread to copy-and-override a map.** `../../../lib/admin/repositories` and `:190`
```dart
Map<String, Object?> _withoutId(Map<String, Object?> m) => {...m}..remove('id');
```
```dart
    await _db.from('tasks').insert({...task.toMap(), 'status': status.name});
```
`{...m}` copies the map (so the original isn't changed). `..remove('id')` is a **cascade**: call `remove` on the copy, but return the copy, not `remove`'s result. In the second line the later `'status'` key overrides the one from `toMap()`.

**Null-aware elements.** `lib/shared/services/sqlite_service.dart:178-181`
```dart
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM reports${status == null ? '' : ' WHERE status = ?'}',
      [?status?.name],
    );
```
`?status?.name`: if `status` is null, the list is `[]`; otherwise `['pending']`. It matches the `?` placeholder that only exists when `status` is set. Also `lib/admin/screens/accounts/csv_preview_screen.dart:15`: `[for (final r in rows) ?r.user]` keeps only the valid users.

Also used in: `for (final` 42 lines in 17 files; spread 10 lines in 6 files.

## Watch out for
- **`{}` with no type is a `Map`, not a `Set`.** Write `<String>{}` for an empty set (as in `account_service.dart:32`).
- **Cascade vs. call.** `{...m}.remove('id')` returns the removed *value*; `..remove` returns the map. Mixing them up is a silent bug.

## Check yourself
1. **Predict:** With `status == null`, what is `[?status?.name]`?
2. **Change it:** Replace `..remove('id')` with `.remove('id')` in `_withoutId`. What type error appears?
3. **Transfer:** Build a list of menu items where "Admin panel" only appears for admins.

<details><summary>Answers</summary>

1. `[]`, an empty list.
2. `.remove` returns `Object?` (the removed value), not `Map<String, Object?>`, so the return type no longer matches.
3. `[const Item('Home'), if (user.isAdmin) const Item('Admin panel'), const Item('Settings')]`.
</details>
