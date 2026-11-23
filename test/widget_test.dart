import 'dart:io';

import 'package:campus_care_app/campus_reports.dart';
import 'package:campus_care_app/main.dart';
import 'package:campus_care_app/reporter_design.dart';
import 'package:campus_care_app/reporter_repository.dart';
import 'package:campus_care_app/tarumt_campus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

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
