import 'dart:io';

import 'package:campus_care_app/reporter/models/assigned_location.dart';
import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/main.dart';
import 'package:campus_care_app/reporter/widgets/reporter_design.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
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
      MaterialApp(
        theme: reporterTheme(),
        home: ReporterApp(campus: campus, repository: repository),
      ),
    );
    await tester.tap(find.text('Continue as demo student'));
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
          home: ReporterApp(campus: campus, repository: repository),
        ),
      );
      Future<void> tap(Finder control) async {
        await tester.ensureVisible(control);
        await tester.tap(control);
        await tester.pumpAndSettle();
      }

      await tap(find.text('Continue as demo student'));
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
