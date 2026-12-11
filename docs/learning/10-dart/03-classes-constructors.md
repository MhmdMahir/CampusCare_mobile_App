# Classes and constructors: `const`, named, factory, initializer lists

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Null safety](02-null-safety.md) · **Mental model:** [Everything is an object](00-how-it-thinks.md#3-everything-is-an-object-data-is-described-by-classes)  
**Official docs:** [Constructors](https://dart.dev/language/constructors)

## In one sentence
A constructor is how an object gets its starting values; Dart has several kinds, and this app uses most of them.

## Why it exists
Data must be valid from the moment it exists. Constructors let you require fields, give defaults, build an object from a database row, or create a single shared instance.

## How it works
| Kind | Looks like | Used for |
|---|---|---|
| Generative with `this.x` | `const Report({required this.id, ...})` | normal objects |
| `const` | `const Report(...)` | compile-time constant, all fields `final` |
| Named | `RejectReasonFormScreen.report(Report r)` | several ways to build the same class |
| Initializer list | `: title = 'Reject report', ...` | set `final` fields before the body runs |
| Factory | `factory Report.fromMap(...)` | return an instance you build yourself. Can't use `this` |
| Private | `SupabaseAuthService._()` | stop other files constructing it |

## In this codebase
**The model pattern.** `lib/shared/models/report.dart:17-29` and `:63-75`, trimmed:
```dart
  const Report({
    required this.id,
    required this.title,
    required this.venue,
    this.room,
    // ...
    this.status = ReportStatus.pending,
    // ...
  });

  factory Report.fromMap(Map<String, Object?> m) => Report(
    id: m['id'] as String,
    title: m['title'] as String,
    // ...
  );
```
- Named parameters in `{}`; `required` ones must be passed; `this.room` is optional and nullable; `status` defaults to `pending`.
- `factory Report.fromMap` turns a database row (a `Map`) into a `Report`. `toMap()` (`:49-61`) goes the other way. Every model has this pair.

**Named constructors with an initializer list.** `lib/admin/screens/review/reject_reason_form_screen.dart:23-30`
```dart
  RejectReasonFormScreen.report(Report r, {super.key})
    : title = 'Reject report',
      summary = ('${r.id} · ${r.title}', '${r.location} · ${r.reportedBy}'),
      reasons = reportRejectReasons,
      detailsHint = 'Explain why this report is rejected',
      helper = 'The reporter will see this reason.',
      submitLabel = 'Submit rejection',
      onSubmit = ((reason) => Repos.reports.reject(r.id, reason));
```
One screen class, two flavours (`.report` and `.task` at `:33-40`). The initializer list (after `:`) fills the `final` fields from the report. `super.key` forwards `key` to the parent `StatefulWidget` constructor (a "super parameter").

**Singleton via private constructor.** `lib/shared/services/supabase_auth_service.dart:7-8`
```dart
  SupabaseAuthService._();
  static final instance = SupabaseAuthService._();
```
Only this file can call `_()`, so `instance` is the only one ever made.

**Assert in an initializer list.** `lib/shared/models/app_notification.dart:28`: `}) : assert(recipientEmail != null || recipientRole != null);` checks a rule in debug builds.

Also used in: 7 `factory` constructors (one per model); `const` constructors on every widget.

## Watch out for
- **`assert` disappears in release builds.** The rule in `AppNotification` isn't enforced in production. Recognise it: business rules that only live in `assert`.
- **`as String` in `fromMap` throws** if the column is null or a different type. See [Generics & casts](09-generics.md).

## Check yourself
1. **Predict:** Can another file write `SupabaseAuthService._()`?
2. **Change it:** Remove `const` from `Report`'s constructor. What still works, and what stops compiling?
3. **Transfer:** You have a `Product` class and data from JSON. Which constructor kind converts the JSON?

<details><summary>Answers</summary>

1. No. `_` names are private to the file (library).
2. `Report(...)` calls still work. Anything written `const Report(...)` stops compiling (none here, but widgets rely on this heavily for `const` widgets).
3. A `factory Product.fromJson(Map<String, Object?> json)`, the same shape as `Report.fromMap`.
</details>
