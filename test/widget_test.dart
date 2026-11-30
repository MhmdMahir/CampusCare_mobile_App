import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/main.dart';
import 'package:campus_care_app/admin/screens/dashboard/all_reports_screen.dart';
import 'package:campus_care_app/admin/screens/accounts/csv_preview_screen.dart';
import 'package:campus_care_app/admin/screens/accounts/csv_import_result_screen.dart';
import 'package:campus_care_app/admin/screens/manage/venue_form_screen.dart';
import 'package:campus_care_app/admin/services/sqlite_service.dart';
import 'package:campus_care_app/admin/services/account_service.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/stub/sample_data.dart';
import 'package:campus_care_app/admin/repositories/repositories.dart';
import 'package:campus_care_app/admin/repositories/sqlite_repositories.dart';
import 'package:campus_care_app/admin/widgets/widgets.dart';

Widget _app(Widget home) => MaterialApp(home: home);

class _ThrowingUsers implements UserRepository {
  @override
  Future<ImportResult> insertAll(List<AppUser> users) =>
      Future.error(Exception('offline'));

  @override
  noSuchMethod(Invocation i) => throw UnimplementedError();
}

Future<void> _openTab(WidgetTester tester, String tab) async {
  await tester.pumpWidget(const MyApp());
  await tester.tap(find.text('Log in'));
  await tester.pumpAndSettle();
  await tester.tap(find.widgetWithText(NavigationDestination, tab));
  await tester.pumpAndSettle();
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  // Fresh seeded in-memory database for every test.
  setUp(() => SqliteService.init(path: inMemoryDatabasePath));
  testWidgets('login → every tab renders', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Campus Care AI'), findsOneWidget);

    for (final (tab, expected) in [
      ('Review', 'Broken ceiling fan'),
      ('Account', 'Admin Office'),
      ('Manage', 'Electrical'),
      ('Profile', '1000012'),
    ]) {
      await tester.tap(find.widgetWithText(NavigationDestination, tab));
      await tester.pumpAndSettle();
      expect(find.text(expected), findsWidgets, reason: tab);
    }
  });

  testWidgets('reject report: reason required, then leaves pending list', (
    tester,
  ) async {
    await _openTab(tester, 'Review');
    expect(find.text('Reports (3)'), findsOneWidget);

    await tester.tap(find.text('Broken ceiling fan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reject'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit rejection'));
    await tester.pumpAndSettle();
    expect(
      find.text('Choose a reason'),
      findsOneWidget,
    ); // blocked without a reason

    await tester.tap(find.byType(DropdownMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Duplicate report').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit rejection'));
    await tester.pumpAndSettle();

    expect(find.text('Reports (2)'), findsOneWidget);
    expect(find.text('Broken ceiling fan'), findsNothing);
  });

  testWidgets('approve report: task form validates and creates a task', (
    tester,
  ) async {
    await _openTab(tester, 'Review');
    await tester.tap(find.text('Wi-Fi keeps dropping'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve & create task'));
    await tester.pumpAndSettle();
    expect(find.text('Pick a due date'), findsOneWidget);

    await tester.tap(find.byType(DropdownMenu<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kumar Raj').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextField, 'Due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve & create task'));
    await tester.pumpAndSettle();

    expect(find.text('Reports (2)'), findsOneWidget);
    final tasks = await SqliteService.instance.tasks();
    expect(tasks.first.reportId, seedReports[1].id);
    expect(tasks.first.assignedTo, '1000031');
  });

  testWidgets('mark task completed removes it from review', (tester) async {
    await _openTab(tester, 'Review');
    await tester.tap(find.text('Tasks (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leaking pipe in washroom'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark completed'));
    await tester.pumpAndSettle();
    expect(find.text('Tasks (1)'), findsOneWidget);
  });

  testWidgets('add category from Manage tab', (tester) async {
    await _openTab(tester, 'Manage');
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Category name'),
      'Security',
    );
    await tester.tap(find.text('Save category'));
    await tester.pumpAndSettle();
    final names = (await SqliteService.instance.categories()).map(
      (c) => c.name,
    );
    expect(names, contains('Security'));
    expect(find.text('Security', skipOffstage: false), findsOneWidget);
  });

  testWidgets('bottom nav slides horizontally between tabs', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    final pager = tester.widget<PageView>(find.byType(PageView)).controller!;
    await tester.tap(find.widgetWithText(NavigationDestination, 'Manage'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(pager.page, inExclusiveRange(2, 3));
    await tester.pumpAndSettle();
    expect(pager.page, 3);
  });

  testWidgets('scrolling a list keeps the search bar in place', (tester) async {
    await _openTab(tester, 'Account');
    final search = find.byType(SearchBar);
    final top = tester.getTopLeft(search).dy;
    await tester.drag(find.byType(StatusTile).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(search).dy, top);
  });

  testWidgets('dashboard scrolls only the recent lists', (tester) async {
    await _openTab(tester, 'Dashboard');
    tester.view.physicalSize = const Size(800, 450);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    final bar = find.text('Ask Campus Care AI');
    final tile = find.text('Total reports');
    final (barY, tileY) = (
      tester.getTopLeft(bar).dy,
      tester.getTopLeft(tile).dy,
    );
    await tester.drag(find.text('Recent reports'), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(bar).dy, barY);
    expect(tester.getTopLeft(tile).dy, tileY);
    final list = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(list.position.pixels, greaterThan(0));
  });

  testWidgets('delete category from edit screen', (tester) async {
    final first = (await SqliteService.instance.categories()).firstWhere(
      (c) => c.name == 'Cleanliness',
    );
    await _openTab(tester, 'Manage');
    await tester.tap(find.text(first.name).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete category'));
    await tester.pumpAndSettle();
    expect(find.text('Delete “${first.name}”?'), findsOneWidget);
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    final ids = (await SqliteService.instance.categories()).map((c) => c.id);
    expect(ids, isNot(contains(first.id)));
    expect(find.text('Category deleted'), findsOneWidget);
    expect(find.text('Edit category'), findsNothing);
  });

  testWidgets('all reports filter chips filter the list', (tester) async {
    await tester.pumpWidget(_app(const AllReportsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Projector not working'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Pending'));
    await tester.pump();
    expect(find.text('Projector not working'), findsNothing);
    expect(find.text('Broken ceiling fan'), findsOneWidget);
  });

  testWidgets('confirmation errors filter + result success/failure', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        CsvPreviewScreen(
          rows: parseAccountsCsv(
            'id,name,role\n9900001,Ravi Kumar,maintenance\n9900002,Lee Xin Yi,boss',
          ),
        ),
      ),
    );
    expect(find.text('9900001@tarc.edu.my'), findsOneWidget);
    expect(find.text('Valid (1)'), findsOneWidget);
    await tester.tap(find.text('Errors (1)'));
    await tester.pump();
    expect(find.text('Ravi Kumar'), findsNothing);
    expect(find.text('row 3 · unknown role'), findsOneWidget);

    await tester.pumpWidget(
      _app(
        CsvPreviewScreen(
          key: const ValueKey('e'),
          rows: parseAccountsCsv('id,name,role\n12,X,boss'),
        ),
      ),
    );
    final confirm = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm & create 0 accounts'),
    );
    expect(confirm.onPressed, isNull);

    await tester.pumpWidget(
      _app(
        const CsvImportResultScreen(
          users: [
            AppUser(
              userId: '9900001',
              name: 'Ravi Kumar',
              email: '9900001@tarc.edu.my',
              role: UserRole.maintenance,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('1 accounts created'), findsOneWidget);

    Repos.users = _ThrowingUsers();
    addTearDown(() => Repos.users = const SqfliteUserRepository());
    await tester.pumpWidget(
      _app(
        const CsvImportResultScreen(
          key: ValueKey('f'),
          users: [
            AppUser(
              userId: '9900009',
              name: 'X',
              email: '9900009@tarc.edu.my',
              role: UserRole.student,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t create accounts'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.textContaining('Exception'), findsNothing);
    expect(
      find.text(
        'Couldn’t reach the server. Try again — accounts that were already created are skipped.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('venue form renders map', (tester) async {
    // Tall screen so the coordinates under the map are built.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const VenueFormScreen()));
    expect(find.byType(FlutterMap), findsOneWidget);
    expect(find.text('Tap the map to drop a pin'), findsOneWidget);
    expect(find.text('3.2155° N, 101.7265° E'), findsOneWidget);
  });

  testWidgets('pull down on a list reloads it with a spinner', (tester) async {
    await tester.pumpWidget(_app(const AllReportsScreen()));
    await tester.pumpAndSettle();
    await SqliteService.instance.rejectReport(
      seedReports[1].id,
      'Duplicate report',
    );
    await tester.fling(
      find.text('Broken ceiling fan'),
      const Offset(0, 400),
      1000,
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(RefreshProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Invalid'), findsWidgets);
  });

  testWidgets('login: empty form uses stub, filled form needs auth', (
    tester,
  ) async {
    await tester.pumpWidget(const MyApp());
    await tester.enterText(find.widgetWithText(TextField, 'Email'), 'a@b.com');
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.text('Enter your password'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Password'), 'x');
    await tester.tap(find.text('Log in'));
    await tester.pump();
    expect(find.textContaining('Supabase isn’t set up'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, 'Email'), '');
    await tester.enterText(find.widgetWithText(TextField, 'Password'), '');
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text('Ask Campus Care AI'), findsOneWidget);
  });

  testWidgets('dashboard AI bar opens the chat', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.tap(find.text('Log in'));
    await tester.pumpAndSettle();
    expect(find.text("What's overdue?"), findsNothing);
    await tester.tap(find.text('Ask Campus Care AI'));
    await tester.pumpAndSettle();
    expect(find.text("What's overdue?"), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text("What's overdue?"), findsNothing);
  });

  testWidgets('user detail shows user id', (tester) async {
    await _openTab(tester, 'Account');
    await tester.tap(find.text('Admin Office').first);
    await tester.pumpAndSettle();
    expect(find.text('ID'), findsOneWidget);
    expect(find.text('1000012'), findsOneWidget);
  });
}
