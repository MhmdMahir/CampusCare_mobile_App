import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/shared/models/app_notification.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/shared/models/category.dart';
import 'package:campus_care_app/shared/models/report.dart';
import 'package:campus_care_app/shared/models/report_feedback.dart';
import 'package:campus_care_app/shared/models/task.dart';
import 'package:campus_care_app/shared/services/database_service.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  late DatabaseService db;

  setUp(
    () async => db = await DatabaseService.init(path: inMemoryDatabasePath),
  );

  Future<AppUser> user(String email) async => (await db.userByEmail(email))!;
  Future<List<NotificationType>> inbox(String email) async => [
    for (final n in await db.notificationsFor(await user(email))) n.type,
  ];

  test('seeds data on first open', () async {
    expect(await db.countReports(status: ReportStatus.pending), 3);
    expect(await db.countTasks(status: TaskStatus.pendingReview), 2);
    expect(await db.countTasks(status: TaskStatus.open), 1);
    final t = (await db.tasks()).firstWhere((t) => t.id == 'T-0086');
    expect(t.reportTitle, 'Leaking pipe in washroom');
    expect(t.location, 'Library · Level 2');
  });

  test(
    'swimlane happy path: submit → approve → self-assign → complete → resolved → feedback',
    () async {
      const student = 'limwj-wm24@student.tarc.edu.my';

      // Student submits → pending, admin notified.
      final reportId = await db.nextReportId();
      expect(reportId, 'R-0143');
      await db.submitReport(
        Report(
          id: reportId,
          title: 'Broken socket',
          venue: 'Block A',
          room: 'A101',
          category: 'Electrical',
          reportedBy: 'Lim Wei Jie',
          submittedAt: DateTime(2026, 11, 26),
          description: 'Socket near the door sparks.',
        ),
      );
      expect((await db.report(reportId)).status, ReportStatus.pending);
      expect(
        await inbox('admin@tarc.edu.my'),
        contains(NotificationType.newReport),
      );

      // Admin approves + creates task with nobody assigned → task open, report in progress.
      final taskId = await db.nextTaskId();
      await db.approveReportWithTask(
        Task(
          id: taskId,
          title: 'Fix socket',
          reportId: reportId,
          dueDate: DateTime(2026, 12, 1),
        ),
      );
      expect((await db.report(reportId)).status, ReportStatus.inProgress);
      Future<Task> load() async =>
          (await db.tasks()).firstWhere((t) => t.id == taskId);
      expect((await load()).status, TaskStatus.open);
      expect(
        await inbox('kumar.raj@tarc.edu.my'),
        contains(NotificationType.taskCreated),
      );
      expect(await inbox(student), contains(NotificationType.taskCreated));

      // Maintenance self-assigns, submits completion → pending review, admin notified.
      await db.selfAssignTask(taskId, 'Kumar Raj');
      expect((await load()).status, TaskStatus.inProgress);
      await db.submitTaskCompletion(taskId, note: 'Replaced the socket.');
      expect((await load()).status, TaskStatus.pendingReview);
      expect(
        await inbox('admin@tarc.edu.my'),
        contains(NotificationType.completionSubmitted),
      );

      // Admin approves completion → task completed, report resolved, student notified.
      await db.approveTaskCompletion(taskId);
      expect((await load()).status, TaskStatus.completed);
      expect((await db.report(reportId)).status, ReportStatus.resolved);
      expect(await inbox(student), contains(NotificationType.reportResolved));

      // Student gives optional feedback.
      await db.insertFeedback(
        ReportFeedback(
          reportId: reportId,
          userEmail: student,
          rating: 5,
          submittedAt: DateTime(2026, 12, 2),
        ),
      );
      expect((await db.feedbackFor(reportId))!.rating, 5);
    },
  );

  test('reject report → invalid with reason, reporter notified', () async {
    await db.rejectReport('R-0141', 'Duplicate report');
    final r = await db.report('R-0141');
    expect(r.status, ReportStatus.invalid);
    expect(r.rejectReason, 'Duplicate report');
    expect(
      await inbox('tanml-wp23@student.tarc.edu.my'),
      contains(NotificationType.reportInvalid),
    );
  });

  test(
    'reject completion → rework, assignee notified, resubmit clears reason',
    () async {
      await db.rejectTaskCompletion('T-0086', 'Still leaking');
      var t = (await db.tasks()).firstWhere((t) => t.id == 'T-0086');
      expect(t.status, TaskStatus.rework);
      expect(t.rejectReason, 'Still leaking');
      expect(
        await inbox('kumar.raj@tarc.edu.my'),
        contains(NotificationType.taskRework),
      );

      await db.submitTaskCompletion(
        'T-0086',
        note: 'Replaced the whole pipe section.',
      );
      t = (await db.tasks()).firstWhere((t) => t.id == 'T-0086');
      expect(t.status, TaskStatus.pendingReview);
      expect(t.rejectReason, isNull);
    },
  );

  test('every write fires the changes notifier', () async {
    var fired = 0;
    db.changes.addListener(() => fired++);
    await db.rejectReport('R-0141', 'Duplicate report');
    expect(fired, 1);
  });

  test('category insert, update, delete', () async {
    await db.insertCategory(
      const ReportCategory(name: 'Security', description: 'Locks, CCTV'),
    );
    final c = (await db.categories()).last;
    expect(c.name, 'Security');
    await db.updateCategory(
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
