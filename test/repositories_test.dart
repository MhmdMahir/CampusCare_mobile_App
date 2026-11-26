import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/shared/repositories/repositories.dart';
import 'package:campus_care_app/shared/repositories/sqlite_repositories.dart';
import 'package:campus_care_app/admin/screens/dashboard/all_reports_screen.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/shared/models/report.dart';
import 'package:campus_care_app/shared/models/report_feedback.dart';
import 'package:campus_care_app/shared/services/sqlite_service.dart';

/// Stand-in for a future SupabaseReportRepository.
class _FakeReports implements ReportRepository {
  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) async => [
    Report(
      id: 'R-9000',
      title: 'From the fake repo',
      venue: 'Block Z',
      category: 'Electrical',
      reportedBy: 'Test',
      submittedAt: DateTime(2026),
      description: '',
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
    await Repos.reports.reject('R-0141', 'Duplicate report');
    expect(fired, 1);
    await Repos.users.insertAll([]);
    expect(fired, 2);
  });

  test('sqflite_skips_existing', () async {
    final res = await Repos.users.insertAll([
      const AppUser(
        name: 'New One',
        email: '9900001@tarc.edu.my',
        role: UserRole.student,
        campusId: '9900001',
      ),
      const AppUser(
        name: 'Dup',
        email: 'admin@tarc.edu.my',
        role: UserRole.admin,
        campusId: '1000012',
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
        reportId: 'R-0135',
        userEmail: 'x@tarc.edu.my',
        rating: 4,
        submittedAt: DateTime(2026),
      ),
    );
    expect((await Repos.reports.feedbackFor('R-0135'))!.rating, 4);
  });

  testWidgets('screens use whatever repository is registered', (tester) async {
    Repos.reports = _FakeReports();
    await tester.pumpWidget(const MaterialApp(home: AllReportsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('From the fake repo'), findsOneWidget);
    expect(find.text('Broken ceiling fan'), findsNothing);
  });
}
