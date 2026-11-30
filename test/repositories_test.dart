import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/admin/repositories/repositories.dart';
import 'package:campus_care_app/admin/repositories/sqlite_repositories.dart';
import 'package:campus_care_app/admin/screens/dashboard/all_reports_screen.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/shared/models/report.dart';
import 'package:campus_care_app/shared/models/report_feedback.dart';
import 'package:campus_care_app/stub/sample_data.dart';
import 'package:campus_care_app/admin/services/sqlite_service.dart';

/// Stand-in for a future SupabaseReportRepository.
class _FakeReports implements ReportRepository {
  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) async => [
    Report(
      id: 'fake',
      reporterId: 'test',
      categoryId: 'fake',
      venueId: 'fake',
      title: 'From the fake repo',
      createdAt: DateTime(2026),
    ),
  ];

  @override
  noSuchMethod(Invocation i) => throw UnimplementedError();
}

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  setUp(() => SqliteService.init(path: inMemoryDatabasePath));
  tearDown(() => Repos.reports = const SqfliteReportRepository());

  test('every repository write fires Repos.changes', () async {
    var fired = 0;
    void listener() => fired++;
    Repos.changes.addListener(listener);
    addTearDown(() => Repos.changes.removeListener(listener));
    await Repos.reports.reject(seedReports[1].id, 'Duplicate report');
    expect(fired, 1);
    await Repos.users.insertAll([]);
    expect(fired, 2);
  });

  test('sqflite_skips_existing', () async {
    final res = await Repos.users.insertAll([
      const AppUser(
        userId: '9900001',
        name: 'New One',
        email: '9900001@tarc.edu.my',
        role: UserRole.student,
      ),
      const AppUser(
        userId: '1000012',
        name: 'Dup',
        email: 'admin@tarc.edu.my',
        role: UserRole.admin,
      ),
    ]);
    expect(res.created, 1);
    expect(res.skipped, ['1000012']);
  });

  test('sqflite repositories read the seeded database', () async {
    expect(await Repos.reports.count(status: ReportStatus.pending), 3);
    expect(
      (await Repos.users.getByEmail('admin@tarc.edu.my'))!.name,
      'Admin Office',
    );
    expect((await Repos.categories.getAll()).length, 6);
  });

  test('feedback round-trips through the report repository', () async {
    await Repos.reports.giveFeedback(
      ReportFeedback(
        reportId: seedReports[6].id,
        userEmail: 'x@tarc.edu.my',
        rating: 4,
        submittedAt: DateTime(2026),
      ),
    );
    expect((await Repos.reports.feedbackFor(seedReports[6].id))!.rating, 4);
  });

  testWidgets('screens use whatever repository is registered', (tester) async {
    Repos.reports = _FakeReports();
    await tester.pumpWidget(const MaterialApp(home: AllReportsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('From the fake repo'), findsOneWidget);
    expect(find.text('Broken ceiling fan'), findsNothing);
  });
}
