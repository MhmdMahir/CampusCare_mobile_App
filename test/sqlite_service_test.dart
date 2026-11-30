import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:campus_care_app/shared/models/app_notification.dart';
import 'package:campus_care_app/shared/models/app_user.dart';
import 'package:campus_care_app/shared/models/category.dart';
import 'package:campus_care_app/shared/models/model_utils.dart';
import 'package:campus_care_app/shared/models/report.dart';
import 'package:campus_care_app/shared/models/report_feedback.dart';
import 'package:campus_care_app/shared/models/task.dart';
import 'package:campus_care_app/admin/services/sqlite_service.dart';
import 'package:campus_care_app/stub/sample_data.dart';

void main() {
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  late SqliteService db;
  final wifi = seedReports[1].id;
  final pipeTask = seedTasks[1].id;

  setUp(() async => db = await SqliteService.init(path: inMemoryDatabasePath));

  Future<AppUser> user(String email) async => (await db.userByEmail(email))!;
  Future<List<NotificationType>> inbox(String email) async => [
    for (final n in await db.notificationsFor(await user(email))) n.type,
  ];

  test('seeds data on first open', () async {
    expect(await db.countReports(status: ReportStatus.pending), 3);
    expect(await db.countTasks(status: TaskStatus.pendingReview), 2);
    expect(await db.countTasks(status: TaskStatus.open), 1);
    final t = (await db.tasks()).firstWhere((t) => t.id == pipeTask);
    expect(t.reportTitle, 'Leaking pipe in washroom');
    expect(t.location, 'Library · Level 2');
  });

  test(
    'swimlane happy path: submit → approve → self-assign → complete → resolved → feedback',
    () async {
      const student = 'limwj-wm24@student.tarc.edu.my';

      // Student submits → pending, admin notified.
      final reportId = newId();
      await db.submitReport(
        Report(
          id: reportId,
          reporterId: '2409876',
          categoryId: seedCategories.first.id,
          venueId: seedVenues.first.id,
          title: 'Broken socket',
          description: 'Socket near the door sparks.',
          createdAt: DateTime(2026, 11, 26),
        ),
      );
      expect((await db.report(reportId)).status, ReportStatus.pending);
      expect(
        await inbox('admin@tarc.edu.my'),
        contains(NotificationType.newReport),
      );

      // Admin approves + creates task with nobody assigned → task open, report in progress.
      final taskId = newId();
      await db.approveReportWithTask(
        Task(
          id: taskId,
          reportId: reportId,
          createdBy: '1000012',
          description: 'Fix socket',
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
      await db.selfAssignTask(taskId, '1000031');
      expect((await load()).status, TaskStatus.assigned);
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
    await db.rejectReport(wifi, 'Duplicate report');
    final r = await db.report(wifi);
    expect(r.status, ReportStatus.invalid);
    expect(r.rejectionReason, 'Duplicate report');
    expect(
      await inbox('tanml-wp23@student.tarc.edu.my'),
      contains(NotificationType.reportInvalid),
    );
  });

  test(
    'reject completion → rework, assignee notified, resubmit clears reason',
    () async {
      await db.rejectTaskCompletion(pipeTask, 'Still leaking');
      var t = (await db.tasks()).firstWhere((t) => t.id == pipeTask);
      expect(t.status, TaskStatus.rework);
      expect(t.rejectReason, 'Still leaking');
      expect(
        await inbox('kumar.raj@tarc.edu.my'),
        contains(NotificationType.taskRework),
      );

      await db.submitTaskCompletion(
        pipeTask,
        note: 'Replaced the whole pipe section.',
      );
      t = (await db.tasks()).firstWhere((t) => t.id == pipeTask);
      expect(t.status, TaskStatus.pendingReview);
      expect(t.rejectReason, isNull);
    },
  );

  test('category insert, update, delete', () async {
    await db.insertCategory(
      ReportCategory(id: newId(), name: 'Security', description: 'Locks, CCTV'),
    );
    final c = (await db.categories()).last;
    expect(c.name, 'Security');
    await db.updateCategory(
      ReportCategory(id: c.id, name: 'Security', description: 'Locks'),
    );
    expect((await db.categories()).last.description, 'Locks');
    await db.deleteCategory(c.id);
    expect((await db.categories()).any((x) => x.name == 'Security'), isFalse);
  });

  test('insertUsers skips duplicate emails', () async {
    final added = await db.insertUsers([
      const AppUser(
        userId: '9900002',
        name: 'Ong Jia Hui',
        email: 'ongjh-wm24@student.tarc.edu.my',
        role: UserRole.student,
      ),
      const AppUser(
        userId: '9900003',
        name: 'Dup',
        email: 'admin@tarc.edu.my',
        role: UserRole.admin,
      ),
    ]);
    expect(added, 1);
  });
}
