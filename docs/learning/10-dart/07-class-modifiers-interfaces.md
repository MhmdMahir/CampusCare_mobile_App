# Interfaces and class modifiers: `abstract interface`, `implements`, `abstract final`

**Technology:** Dart 3.13  
**Category:** core  
**Builds on:** [Classes & constructors](03-classes-constructors.md), [Futures](01-futures-async-await.md) · **Mental model:** [Everything is an object](00-how-it-thinks.md#3-everything-is-an-object-data-is-described-by-classes)  
**Official docs:** [Class modifiers](https://dart.dev/language/class-modifiers)

## In one sentence
An interface is a list of methods a class promises to have; class modifiers (`interface`, `final`, `sealed`, `base`, `abstract`) say how other code may use, extend or implement a class.

## Why it exists
This app must run against SQLite *or* Supabase. If screens called SQLite directly, switching would mean editing every screen. Instead screens depend on an **interface** (`ReportRepository`) and two classes **implement** it. Swapping is then one assignment.

## How it works
- Every Dart class is implicitly an interface. `implements X` means "I provide every member of X myself".
- `abstract` = can't be instantiated; may have methods with no body.
- `interface` = outside this library, others may *implement* but not *extend* it.
- `final` = outside this library, nobody may extend or implement it.
- `abstract final class` with only static members = a namespace that can't be instantiated or subclassed.
- `@override` marks a member that fulfils the interface; the analyser warns if it doesn't match.

## In this codebase
**The interface.** `../../../lib/admin/repositories`, trimmed:
```dart
abstract interface class ReportRepository {
  Future<List<Report>> getAll({ReportStatus? status, int? limit});
  Future<Report> getById(String id);
  // ...
  /// Admin: reject report → invalid, reporter notified.
  Future<void> reject(String reportId, String reason);
  // ...
}
```
Only signatures. No database code at all.

**Two implementations.** `../../../lib/admin/repositories` and `../../../lib/admin/repositories`
```dart
class SupabaseReportRepository implements ReportRepository {
  const SupabaseReportRepository();
```
```dart
class SqfliteReportRepository implements ReportRepository {
  const SqfliteReportRepository();
```

**The switchboard.** `../../../lib/admin/repositories`, trimmed:
```dart
abstract final class Repos {
  static final changes = ValueNotifier(0);

  static ReportRepository reports = const SqfliteReportRepository();
  // ...
  static void useSupabase() {
    reports = const SupabaseReportRepository();
    // ...
  }
```
`Repos.reports` has the *interface* type, so it can hold either class. `abstract final` means nobody can write `Repos()` or subclass it: it's just a home for statics.

**A fake for tests.** `test/repositories_test.dart:14-30` implements `ReportRepository` with canned data and uses `noSuchMethod` to avoid writing every method.

Also used in: 6 interfaces, 12 `implements` lines.

## Watch out for
- **Interfaces drift.** Add a method to the interface and both implementations must change, or the code won't compile. That's a feature, but the *behaviour* can still differ (Supabase writes aren't in a transaction; SQLite writes are). See [spot-check](../90-spot-check.md#data-consistency).
- **Global mutable statics.** `Repos.reports` can be reassigned from anywhere. Recognise it: `static` non-`final` fields used as configuration.

## Check yourself
1. **Predict:** Could a screen call `Repos.reports.submitReport(...)` (an `SqliteService` method)?
2. **Change it:** Add `Future<void> archive(String id);` to `ReportRepository`. What happens when you compile?
3. **Transfer:** You want to swap a real payment API for a fake in demos. Sketch the shape.

<details><summary>Answers</summary>

1. No. `Repos.reports` is typed as `ReportRepository`, which has no `submitReport`; only `submit`.
2. Both `SqfliteReportRepository` and `SupabaseReportRepository` fail with "missing concrete implementation". The test fake doesn't, because it has `noSuchMethod`.
3. `abstract interface class Payments { Future<Receipt> charge(Money m); }` with `StripePayments implements Payments` and `FakePayments implements Payments`, plus one place that picks which one is used.
</details>
