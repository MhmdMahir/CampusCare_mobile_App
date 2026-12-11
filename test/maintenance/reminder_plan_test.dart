import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/maintenance_task.dart';
import 'package:campus_care_app/maintenance/models/reminder_plan.dart';

MaintenanceTask _task(
  String id,
  String status, {
  String? assignedTo = 'me',
  DateTime? dueAt,
}) {
  return MaintenanceTask(
    id: id,
    reportId: '',
    title: 'Fix fan',
    venueName: '',
    categoryName: '',
    instructions: '',
    priority: 'medium',
    status: status,
    assignedTo: assignedTo,
    dueAt: dueAt,
  );
}

void main() {
  final now = DateTime(2026, 12, 15, 10);

  test('plans a day-before and an at-due reminder', () {
    final plans = ReminderPlanner.plan(
      [_task('t1', TaskStatus.assigned, dueAt: DateTime(2026, 12, 18, 9))],
      userId: 'me',
      now: now,
    );
    expect(plans.map((p) => p.at), [
      DateTime(2026, 12, 17, 9),
      DateTime(2026, 12, 18, 9),
    ]);
    expect(plans.first.title, 'Task due tomorrow');
  });

  test('skips the day-before reminder when it is already past', () {
    final plans = ReminderPlanner.plan(
      [_task('t1', TaskStatus.rework, dueAt: DateTime(2026, 12, 15, 20))],
      userId: 'me',
      now: now,
    );
    expect(plans.map((p) => p.title), ['Task is now overdue']);
  });

  test('no reminders for finished, pending, unassigned or past tasks', () {
    final due = DateTime(2026, 12, 20);
    final plans = ReminderPlanner.plan(
      [
        _task('a', TaskStatus.completed, dueAt: due),
        _task('b', TaskStatus.pendingReview, dueAt: due),
        _task('c', TaskStatus.open, assignedTo: null, dueAt: due),
        _task('d', TaskStatus.assigned, dueAt: DateTime(2026, 12, 1)),
        _task('e', TaskStatus.assigned, assignedTo: 'someone-else', dueAt: due),
      ],
      userId: 'me',
      now: now,
    );
    expect(plans, isEmpty);
  });

  test('reminder ids are stable and fit in 32 bits', () {
    const id = '00000000-0000-4000-8000-00000000e008';
    expect(ReminderPlanner.baseId(id), ReminderPlanner.baseId(id));
    expect(ReminderPlanner.baseId(id).isEven, isTrue);
    expect(ReminderPlanner.baseId(id) + 1, lessThan(0x7fffffff));
  });

  test('due soon means unfinished and due within 24 hours', () {
    expect(
      _task('x', TaskStatus.assigned, dueAt: DateTime(2026, 12, 16, 8))
          .isDueSoonAt(now),
      isTrue,
    );
    expect(
      _task('y', TaskStatus.assigned, dueAt: DateTime(2026, 12, 17))
          .isDueSoonAt(now),
      isFalse,
    );
    expect(
      _task('z', TaskStatus.pendingReview, dueAt: DateTime(2026, 12, 16))
          .isDueSoonAt(now),
      isFalse,
    );
  });
}
