# Testing: unit tests and widget tests

**Technology:** `flutter_test` (Flutter 3.47 SDK), `sqflite_common_ffi` 2.4.7  
**Category:** core  
**Builds on:** [Repositories & change notifier](09-repository-pattern-change-notifier.md), [Functions as values](../10-dart/08-functions-closures-tearoffs.md) · **Mental model:** [UI = f(state)](00-how-it-thinks.md#2-ui--fstate-change-state-then-ask-for-a-rebuild)  
**Official docs:** [An introduction to widget testing](https://docs.flutter.dev/cookbook/testing/widget/introduction)

## In one sentence
`testWidgets` builds a widget in a fake environment, lets you tap and type, then checks what's on screen; plain `test` checks Dart logic.

## Why it exists
Clicking through every flow by hand after each change doesn't scale. Widget tests run in seconds without a device.

## How it works
- `tester.pumpWidget(w)` builds `w`. Wrap it in `MaterialApp` so theme/navigator exist.
- Finders: `find.text`, `find.byType`, `find.byIcon`, `find.widgetWithText`.
- Actions: `tester.tap`, `tester.enterText`.
- **After a state change, call `tester.pump()`** (one frame) or `pumpAndSettle()` (until animations finish). The widget isn't rebuilt automatically.
- Matchers: `findsOneWidget`, `findsNothing`, `findsWidgets`.
- Inject fakes instead of real network calls.

## In this codebase
`test/chat_panel_test.dart:7-19`
```dart
Widget host(Future<String> Function(String) send) => MaterialApp(
  home: Scaffold(body: ChatPanel(send: send)),
);

void main() {
  testWidgets('sends a question and shows both bubbles', (tester) async {
    await tester.pumpWidget(host((q) async => 'There are 3 overdue tasks.'));
    await tester.enterText(find.byType(TextField), 'what is overdue?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('what is overdue?'), findsOneWidget);
    expect(find.text('There are 3 overdue tasks.'), findsOneWidget);
  });
```
`ChatPanel` accepts an optional `send` function ([functions as values](../10-dart/08-functions-closures-tearoffs.md)), so the test passes a fake that answers instantly. No Supabase, no network.

**A real database, in memory.** `test/widget_test.dart:37-41`
```dart
void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  // Fresh seeded in-memory database for every test.
  setUp(() => SqliteService.init(path: inMemoryDatabasePath));
```
sqflite's FFI variant runs SQLite on your computer; `inMemoryDatabasePath` gives every test a fresh seeded database.

**Controlling time with a `Completer`.** `test/chat_panel_test.dart:35-54` holds the fake's reply open to check the send button is disabled while waiting.

Also used in: `test/widget_test.dart` (368 lines: tabs, reject flow, CSV import), `test/sqlite_service_test.dart`, `test/account_service_test.dart` (pure CSV parsing), `test/repositories_test.dart`.

## Watch out for
- **Supabase code is untested here.** All Dart tests use SQLite, so `supabase_repositories.dart` has no automated coverage. See [spot-check](../90-spot-check.md#testing-gaps).
- **Shared static state** (`Repos`, `SqliteService._instance`) leaks between tests unless reset, as `test/repositories_test.dart:36` does.
- **Forgetting `pump`** makes a passing feature look broken.

## Check yourself
1. **Predict:** In the first test, delete `await tester.pumpAndSettle();`. Which `expect` fails?
2. **Change it:** Remove the `send:` parameter from `host`. What does the test now try to call?
3. **Transfer:** Test that the Venue form shows "Enter a name" when saved empty. List the steps.

<details><summary>Answers</summary>

1. Both may fail: the reply bubble needs the fake's Future to complete and a rebuild; even the user bubble needs one frame after `setState`.
2. The real `ChatService().send`, which calls `Supabase.instance`, which isn't initialised in tests, so it throws (caught and turned into "No connection" text).
3. `pumpWidget(MaterialApp(home: VenueFormScreen()))`, `tap(find.text('Save venue'))`, `pump()`, `expect(find.text('Enter a name'), findsOneWidget)`.
</details>
