import 'package:campus_care_app/reporter/models/assigned_location.dart';
import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/reporter/views/reporter_app.dart';
import 'package:campus_care_app/reporter/widgets/reporter_design.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
import 'package:campus_care_app/reporter/views/campus_issue_map.dart';
import 'package:campus_care_app/reporter/views/report_form.dart';
import 'package:campus_care_app/reporter/models/tarumt_campus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TarumtCampus campus;
  setUpAll(() async {
    await (FontLoader(
      'Inter',
    )..addFont(rootBundle.load('assets/fonts/Inter.ttf'))).load();
    campus = await TarumtCampus.load();
  });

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

  testWidgets('Campus map stays in bounds and opens a venue report', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final library = campus.venues.firstWhere((venue) => venue.name == 'Library');
    final assignedMap = campus.withVenues([library]);
    final report = CampusReport(
      ReportDraft(
        id: 'report-id',
        locationId: library.id,
        category: 'Electrical',
        venue: library.name,
        point: library.point,
        title: 'Broken lab light',
        details: 'The entrance light is out.',
      ),
      [(status: ReportStatus.pending, date: DateTime.now(), note: null)],
    );
    CampusReport? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: reporterTheme(),
        home: Scaffold(
          body: CampusIssueMap(
            campus: assignedMap,
            reports: [report],
            onNewReport: () {},
            onOpenReport: (value) => opened = value,
          ),
        ),
      ),
    );
    final map = tester.widget<FlutterMap>(find.byType(FlutterMap)).mapController!;
    map.move(const LatLng(3.219, 101.737), 18);
    await tester.pump();
    expect(assignedMap.contains(map.camera.center), isTrue);
    await tester.tap(find.byTooltip('Fit entire campus'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'Library');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Library, 1 report'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Library reports'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Broken lab light'));
    await tester.pumpAndSettle();
    expect(opened, same(report));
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
        home: ReportForm(repository: repository),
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
    // Change campuses through the selected campus control to reset its dependent fields.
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
          home: ReporterApp(repository: repository),
        ),
      );
      Future<void> tap(Finder control) async {
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tester.enterText(find.byType(TextField).at(0), 'reporter@example.invalid');
      await tester.enterText(find.byType(TextField).at(1), 'test-password');
      await tap(find.text('Sign in'));
      expect(find.text('Welcome, Campus Reporter'), findsOneWidget);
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
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}

class _MemoryRepository implements ReporterRepository {
  final _reports = <CampusReport>[];

  @override
  Future<List<AssignedLocation>> assignedLocations() async => const [];

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
  }) async => (
    email: email,
    id: 'reporter-id',
    role: ReporterRole.student,
    name: 'Campus Reporter',
  );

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
