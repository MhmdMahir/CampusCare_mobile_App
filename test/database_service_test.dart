import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/admin/models/category.dart';
import 'package:campus_care_app/admin/models/report.dart';
import 'package:campus_care_app/admin/models/task.dart';
import 'package:campus_care_app/admin/models/app_user.dart';
import 'package:campus_care_app/shared/services/database_service.dart';

void main() {
  sqfliteFfiInit();
  late DatabaseService db;

  setUp(() async {
    db = await DatabaseService.init(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfiNoIsolate,
    );
  });

  test('seeds data on first open', () async {
    expect(await db.countReports(status: ReportStatus.pending), 3);
    expect(await db.countTasks(status: TaskStatus.pendingReview), 2);
    expect((await db.users(role: UserRole.maintenance)).length, 3);
    final t = (await db.tasks()).firstWhere((t) => t.id == 'T-0086');
    expect(t.reportTitle, 'Leaking pipe in washroom');
    expect(t.location, 'Library · Level 2');
  });

  test('approve report creates task and updates status', () async {
    final id = await db.nextTaskId();
    expect(id, 'T-0088');
    await db.approveReportWithTask(
      Task(
        id: id,
        title: 'Fix fan',
        reportId: 'R-0142',
        assignee: 'Kumar Raj',
        dueDate: DateTime(2026, 12, 1),
      ),
    );
    expect(await db.countReports(status: ReportStatus.pending), 2);
    expect(
      (await db.tasks(
        status: TaskStatus.assigned,
      )).any((t) => t.id == 'T-0088'),
      isTrue,
    );
  });

  test('reject report stores reason; changes notifier fires', () async {
    var fired = 0;
    db.changes.addListener(() => fired++);
    await db.setReportStatus(
      'R-0141',
      ReportStatus.rejected,
      rejectReason: 'Duplicate report',
    );
    final r = (await db.reports(
      status: ReportStatus.rejected,
    )).firstWhere((r) => r.id == 'R-0141');
    expect(r.rejectReason, 'Duplicate report');
    expect(fired, 1);
  });

  test('category insert, update, delete', () async {
    await db.saveCategory(
      const ReportCategory(name: 'Security', description: 'Locks, CCTV'),
    );
    var c = (await db.categories()).last;
    expect(c.name, 'Security');
    await db.saveCategory(
      ReportCategory(id: c.id, name: 'Security', description: 'Locks'),
    );
    expect((await db.categories()).last.description, 'Locks');
    await db.deleteCategory(c.id!);
    expect((await db.categories()).any((x) => x.name == 'Security'), isFalse);
  });

  test('insertUsers skips duplicate emails', () async {
    final added = await db.insertUsers([
      const AppUser(
        name: 'Ong Jia Hui',
        email: 'ongjh-wm24@student.tarc.edu.my',
        role: UserRole.student,
      ),
      const AppUser(
        name: 'Dup',
        email: 'admin@tarc.edu.my',
        role: UserRole.admin,
      ),
    ]);
    expect(added, 1);
  });
}
