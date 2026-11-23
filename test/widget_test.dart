import 'dart:io';

import 'package:campus_care_app/campus_reports.dart';
import 'package:campus_care_app/main.dart';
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
    tester.view.physicalSize = const Size(400, 820);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repository = _MemoryRepository();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Inter'),
        home: ReporterApp(campus: campus, repository: repository),
      ),
    );
    await tester.tap(find.text('Continue as demo student'));
    await tester.pumpAndSettle();

    expect(find.text('TAR UMT KL Campus'), findsOneWidget);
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
    await tester.tap(find.text('Category'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(reportCategories.first).last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Title'),
      'Broken lab light',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Issue details'),
      'The entrance light is out.',
    );
    await tester.ensureVisible(find.text('Submit report'));
    await tester.tap(find.text('Submit report'));
    await tester.pumpAndSettle();
    expect(find.text('My reports'), findsOneWidget);
    expect(find.text('Library · Pending'), findsOneWidget);

    await tester.tap(find.text('Map').first);
    await tester.pumpAndSettle();
    final pin = find.bySemanticsLabel('Library, 1 report');
    expect(pin.hitTestable(), findsOneWidget);
    await tester.tap(pin);
    await tester.pumpAndSettle();
    expect(find.text('Report details'), findsOneWidget);
    expect(find.text('The entrance light is out.'), findsOneWidget);
    expect(find.text('Give feedback'), findsNothing);
  });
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
  Future<void> giveFeedback(
    String reportId,
    ResolutionFeedback feedback,
  ) async {}

  @override
  void signOut() {}
}
