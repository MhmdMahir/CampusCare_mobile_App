# Enhanced enums

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Classes & constructors](03-classes-constructors.md) · **Mental model:** [Static types, checked at runtime too](00-how-it-thinks.md#4-static-types-inferred-checked-at-runtime-too)  
**Official docs:** [Enumerated types](https://dart.dev/language/enums)

## In one sentence
An enum is a fixed list of named values; "enhanced" enums can also carry fields, like a display label.

## Why it exists
A report's status is one of exactly four things. Using a `String` would let typos like `'Pendng'` slip in. An enum makes the compiler check every value, and `switch` can check you handled them all.

## How it works
- Each value is a constant object. Fields must be `final`; the constructor must be `const`.
- `.name` gives the identifier as a string (`'inProgress'`).
- `Enum.values` lists all values; `.values.byName('x')` looks one up and throws if missing.
- You can't subclass an enum or add values at runtime.

## In this codebase
`lib/shared/models/report.dart:5-13`
```dart
enum ReportStatus {
  pending('Pending'),
  inProgress('In progress'),
  resolved('Resolved'),
  invalid('Invalid');

  const ReportStatus(this.label);
  final String label;
}
```
Two strings per value: `.name` (`'inProgress'`) is what's **stored** in the database; `.label` (`'In progress'`) is what's **shown**.

Store and load, `lib/shared/models/report.dart:57` and `:71`:
```dart
    'status': status.name,
```
```dart
    status: ReportStatus.values.byName(m['status'] as String),
```

Using `values` to build UI, `lib/admin/screens/dashboard/all_reports_screen.dart:22`:
```dart
          filters: ['All', for (final s in ReportStatus.values) s.label],
```
Add a status to the enum and the filter chip appears automatically.

Also used in: `TaskStatus`, `TaskPriority` (`lib/shared/models/task.dart:6-24`), `UserRole` (`lib/shared/models/app_user.dart:1-9`), `NotificationType`. `byName` 6 times in 4 files. The edge function repeats the same strings by hand (`supabase/functions/chat/tools.ts:3-4`).

## Watch out for
- **Renaming an enum value breaks stored data.** Rename `inProgress` and every row saying `'inProgress'` makes `byName` throw. Recognise it: `.name` being written to storage.
- **Two sources of truth.** The TypeScript `REPORT_STATUS` list must match the Dart enum by hand.

## Check yourself
1. **Predict:** What does `ReportStatus.values.byName('done')` do?
2. **Change it:** You add `ReportStatus.archived('Archived')`. Which screens change with no other edits?
3. **Transfer:** Model a traffic light with a colour hex code per value.

<details><summary>Answers</summary>

1. Throws an `ArgumentError` because no value is named `done`.
2. Every place that loops `ReportStatus.values`, e.g. the filter chips in `all_reports_screen.dart:22`. The edge function's `REPORT_STATUS` would still be out of date.
3. `enum Light { red(0xFFFF0000), amber(0xFFFFBF00), green(0xFF00FF00); const Light(this.hex); final int hex; }`
</details>
