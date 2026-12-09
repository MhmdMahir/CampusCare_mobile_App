import 'dart:io';

import 'package:campus_care_app/admin/repositories/repositories.dart';
import 'package:campus_care_app/admin/repositories/sqlite_repositories.dart';
import 'package:campus_care_app/admin/screens/accounts/csv_import_result_screen.dart';
import 'package:campus_care_app/admin/screens/accounts/csv_preview_screen.dart';
import 'package:campus_care_app/admin/screens/dashboard/all_reports_screen.dart';
import 'package:campus_care_app/admin/screens/manage/venue_form_screen.dart';
import 'package:campus_care_app/admin/services/account_service.dart';
import 'package:campus_care_app/admin/services/sqlite_service.dart';
import 'package:campus_care_app/admin/widgets/widgets.dart';
import 'package:campus_care_app/main.dart';
import 'package:campus_care_app/reporter/models/assigned_location.dart';
import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/reporter/models/tarumt_campus.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
import 'package:campus_care_app/reporter/views/report_form.dart';
import 'package:campus_care_app/reporter/views/reporter_app.dart';
import 'package:campus_care_app/reporter/views/reporter_home.dart';
import 'package:campus_care_app/reporter/widgets/reporter_design.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/stub/sample_data.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Widget _app(Widget home) => MaterialApp(home: home);

Widget _demoHome(TarumtCampus campus, ReporterRepository repository) =>
    ReporterHome(
      campus: campus,
      repository: repository,
      reporter: (id: 'demo', email: '', role: ReporterRole.student),
      onSignOut: () {},
    );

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
  TestWidgetsFlutterBinding.ensureInitialized();
  late TarumtCampus campus;
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    campus = await TarumtCampus.load();
  });

  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  setUp(() => SqliteService.init(path: inMemoryDatabasePath));

  const photo =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVQIHWP4DwABAgEAHZsowQAAAABJRU5ErkJggg==';

  test(
    'Reference map keeps campus geometry and only supplied in-bounds venues',
    () {
      final reference = campus.withVenues([
        (id: 'outside', name: 'Outside', point: const LatLng(0, 0)),
        (id: 'saved', name: 'Saved venue', point: campus.bounds.center),
      ]);
      expect(reference.boundary, campus.boundary);
      expect(reference.venues.map((venue) => venue.id), ['saved']);
      expect(campus.withVenues([]).venues, isEmpty);
    },
  );

  test(
    'Demo reports persist, enforce campus bounds and separate accounts',
    () async {
      final documents = await Directory.systemTemp.createTemp('tarumt_test');
      addTearDown(() => documents.delete(recursive: true));
      DemoReporterRepository open() =>
          DemoReporterRepository(campus, directory: () async => documents);

      final first = open();
      await first.signIn();
      final sample = await first.reports();
      final location = campus.venue('way/545244087')!;
      final report = ReportDraft(
        id: 'test-report',
        category: reportCategories.first,
        venue: location.name,
        point: location.point,
        title: 'Broken lab light',
        details: 'The light over the entrance does not switch on.',
        photos: const [photo],
      );
      await expectLater(
        first.submit(
          ReportDraft(
            id: 'outside',
            category: report.category,
            venue: 'Outside campus',
            point: const LatLng(3.219, 101.737),
            title: report.title,
            details: report.details,
          ),
        ),
        throwsA(isA<ReporterException>()),
      );
      await first.submit(report);
      await first.submit(report);
      expect(
        (await first.reports()).where((r) => r.draft.id == report.id),
        hasLength(1),
      );
      await expectLater(
        first.giveFeedback(report.id, (
          rating: 4,
          comment: 'Pending reports cannot receive feedback.',
        )),
        throwsA(isA<ReporterException>()),
      );
      final resolved = sample.singleWhere(
        (report) => report.status == ReportStatus.resolved,
      );
      await first.giveFeedback(resolved.draft.id, (
        rating: 5,
        comment: 'Thank you',
      ));

      final reopened = open();
      await reopened.signIn();
      final reports = await reopened.reports();
      expect(reports.first.status, ReportStatus.pending);
      expect(await reopened.photosFor(reports.first), [photo]);
      expect(
        reports
            .singleWhere((report) => report.draft.id == resolved.draft.id)
            .feedback
            ?.rating,
        5,
      );
      await reopened.signIn(demoRole: ReporterRole.staff);
      expect(
        (await reopened.reports()).any((r) => r.draft.id == report.id),
        isFalse,
      );
    },
  );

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

    await tester.tap(find.widgetWithText(TextField, 'Due date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Approve & create task'));
    await tester.pumpAndSettle();

    expect(find.text('Reports (2)'), findsOneWidget);
    final tasks = await SqliteService.instance.tasks();
    expect(tasks.first.reportId, seedReports[1].id);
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

  testWidgets('Registration validates credentials and returns to sign-in', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var signups = 0;
    final client = MockClient((request) async {
      expect(request.url.path, '/auth/v1/signup');
      expect(request.body, contains('reporter@example.invalid'));
      signups++;
      return http.Response('{}', 200);
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        theme: reporterTheme(),
        home: ReporterApp(
          repository: SharedReporterRepository(
            'https://example.invalid',
            'sb_publishable_test',
            client: client,
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      final target = find.text(label);
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap('Create an account');
    expect(find.text('Create account'), findsOneWidget);
    await tap('Register');
    expect(find.text('Enter a valid campus email.'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'reporter@example.invalid');
    await tester.enterText(fields.at(1), 'test-password');
    await tester.enterText(fields.at(2), 'test-password');
    await tap('Register');
    expect(signups, 1);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.textContaining('Registration requested.'), findsOneWidget);
  });

  testWidgets('Signs in, submits a venue report and opens it from the map', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _MemoryRepository();
    await tester.pumpWidget(
      MaterialApp(theme: reporterTheme(), home: _demoHome(campus, repository)),
    );
    await tester.pumpAndSettle();

    expect(find.text('CampusCare'), findsOneWidget);
    await tester.tap(find.byTooltip('Campus Issue Map'));
    await tester.pumpAndSettle();
    expect(find.text('Campus Issue Map'), findsOneWidget);
    final map = tester
        .widget<FlutterMap>(find.byType(FlutterMap))
        .mapController!;
    map.move(const LatLng(3.219, 101.737), 18);
    await tester.pump();
    expect(campus.contains(map.camera.center), isTrue);
    await tester.tap(find.byTooltip('Fit entire campus'));
    await tester.pumpAndSettle();
    expect(campus.contains(map.camera.center), isTrue);

    await tester.enterText(find.byType(TextField), 'Library');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report here'));
    await tester.pumpAndSettle();
    Future<void> tapText(String text) async {
      final button = find.text(text);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tapText('Electrical');
    await tester.enterText(find.byType(TextFormField), 'Broken lab light');
    await tapText('Continue to location');
    expect(find.text('Check selected location'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Entrance');
    await tapText('Continue to details');
    await tester.enterText(
      find.byType(TextFormField),
      'The entrance light is out.',
    );
    await tapText('Review report');
    expect(find.text('Library · Entrance'), findsOneWidget);
    expect(await repository.reports(), isEmpty);
    await tapText('Edit details');
    expect(find.text('The entrance light is out.'), findsOneWidget);
    await tapText('Review report');
    await tapText('Submit report');
    expect(find.text('Report submitted'), findsOneWidget);
    await tapText('Back to home');
    expect(find.text('CampusCare'), findsOneWidget);
    await tester.tap(find.byTooltip('Campus Issue Map'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Library');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Library'));
    await tester.pumpAndSettle();
    final pin = find.bySemanticsLabel('Library, 1 report');
    expect(pin.hitTestable(), findsOneWidget);
    await tester.tap(pin);
    await tester.pumpAndSettle();
    await tapText('View Library reports');
    await tapText('Broken lab light');
    expect(find.text('Report details'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('The entrance light is out.'),
      140,
    );
    expect(find.text('The entrance light is out.'), findsOneWidget);
    expect(find.text('Give feedback'), findsNothing);
  });

  testWidgets('Shared report wizard refreshes a revoked assignment', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _AssignedLocationRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: reporterTheme(),
        home: ReportForm(campus: campus, repository: repository),
      ),
    );
    Future<void> tapText(String text, {bool last = false}) async {
      final matches = find.text(text);
      final button = last ? matches.last : matches;
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
    }

    await tapText('Electrical');
    await tester.enterText(find.byType(TextFormField), 'Broken light');
    await tapText('Continue to location');
    final continueButton = find.widgetWithText(
      FilledButton,
      'Continue to details',
    );
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    expect(find.byTooltip('Choose on map'), findsNothing);
    Future<void> chooseCampus(String name) async {
      final dropdown = find.byType(DropdownButton<String>).first;
      await tester.tap(dropdown);
      await tester.pumpAndSettle();
      await tapText(name, last: true);
    }

    await chooseCampus('Main Campus');
    expect(find.text('D201 · Main Campus'), findsOneWidget);
    await chooseCampus('Branch Campus');
    expect(find.text('D201 · Main Campus'), findsNothing);
    expect(find.text('A001 · Branch Campus'), findsOneWidget);
    await tapText('Continue to details');
    await tester.enterText(
      find.byType(TextFormField),
      'The entrance light is out.',
    );
    await tapText('Review report');
    await tapText('Submit report');
    expect(find.text('Select location'), findsOneWidget);
    expect(find.textContaining('no longer assigned'), findsOneWidget);
    expect(find.text('D201 · Main Campus'), findsOneWidget);
    await tapText('Continue to details');
    expect(find.text('The entrance light is out.'), findsOneWidget);
    await tapText('Review report');
    await tapText('Submit report');
    expect(find.text('Report submitted'), findsOneWidget);
    final saved = (await repository.reports()).single.draft;
    expect(saved.locationId, 'main-room');
    expect(saved.point, const LatLng(3.217, 101.731));
  });

  testWidgets(
    'Resolved feedback and rejected reasons are reachable from reports',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final venue = campus.venue('way/545244087')!;
      final repository = _MemoryRepository();
      for (final (status, title, note) in [
        (ReportStatus.resolved, 'Fan fixed', 'Fan replaced'),
        (
          ReportStatus.invalid,
          'Duplicate chair report',
          'Already being repaired',
        ),
      ]) {
        final draft = ReportDraft(
          id: status.name,
          category: reportCategories.first,
          venue: venue.name,
          point: venue.point,
          title: title,
          details: 'At the library entrance.',
        );
        await repository.submit(draft);
        final pending = repository._reports.removeLast();
        repository._reports.add(
          CampusReport(draft, [
            ...pending.updates,
            (status: status, date: DateTime.now(), note: note),
          ]),
        );
      }

      await tester.pumpWidget(
        MaterialApp(
          theme: reporterTheme(),
          home: _demoHome(campus, repository),
        ),
      );
      Future<void> tap(Finder control) async {
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tester.pumpAndSettle();
      await tap(find.text('Reports'));
      await tap(find.text('Fan fixed'));
      expect(find.text('Issue resolved'), findsOneWidget);
      await tap(find.text('Give feedback'));
      await tap(find.byTooltip('Rate 4 of 5'));
      await tester.enterText(find.byType(TextField), 'Repair is working.');
      await tap(find.text('Submit feedback'));
      expect(find.text('Your feedback'), findsOneWidget);
      expect(find.text('4 of 5'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tap(find.text('Duplicate chair report'));
      expect(find.text('Admin response'), findsOneWidget);
      expect(find.text('Already being repaired'), findsOneWidget);
    },
  );
}

class _MemoryRepository implements ReporterRepository {
  final _reports = <CampusReport>[];

  @override
  bool get isDemo => true;

  @override
  Future<List<AssignedLocation>> assignedLocations() async => const [];

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  }) async => (email: email, id: 'demo', role: demoRole);

  @override
  Future<List<CampusReport>> reports() async => List.of(_reports);

  @override
  Future<void> submit(ReportDraft draft) async {
    _reports.add(
      CampusReport(draft, [
        (status: ReportStatus.pending, date: DateTime.now(), note: null),
      ]),
    );
  }

  @override
  Future<List<String>> photosFor(CampusReport report) async =>
      report.draft.photos;

  @override
  Future<void> giveFeedback(
    String reportId,
    ResolutionFeedback feedback,
  ) async {
    final index = _reports.indexWhere((report) => report.draft.id == reportId);
    final report = _reports[index];
    _reports[index] = CampusReport(
      report.draft,
      report.updates,
      feedback: feedback,
    );
  }

  @override
  void signOut() {}
}

class _AssignedLocationRepository extends _MemoryRepository {
  static const _main = AssignedLocation(
    id: 'main-room',
    campusId: 'main',
    campus: 'Main Campus',
    block: 'Block D',
    floor: 'Level 2',
    room: 'D201',
    point: LatLng(3.217, 101.731),
  );

  static const _branch = AssignedLocation(
    id: 'branch-room',
    campusId: 'branch',
    campus: 'Branch Campus',
    block: 'Block A',
    floor: 'Ground',
    room: 'A001',
    point: LatLng(5.4, 100.3),
  );
  bool _branchRevoked = false;

  @override
  bool get isDemo => false;

  @override
  Future<List<AssignedLocation>> assignedLocations() async => [
    _main,
    if (!_branchRevoked) _branch,
  ];

  @override
  Future<void> submit(ReportDraft draft) async {
    if (draft.locationId == _branch.id) {
      _branchRevoked = true;
      throw const LocationAssignmentException();
    }
    expect(draft.locationId, _main.id);
    await super.submit(draft);
  }
}
