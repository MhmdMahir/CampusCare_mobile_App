import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/dashboard_summary.dart';
import 'package:campus_care_app/maintenance/models/maintenance_task.dart';

MaintenanceTask _task(
  String id,
  String status, {
  String? assignedTo = 'u1',
  DateTime? dueAt,
  DateTime? completedAt,
}) {
  return MaintenanceTask(
    id: id,
    reportId: '',
    title: id,
    venueName: '',
    categoryName: '',
    instructions: '',
    priority: 'medium',
    status: status,
    assignedTo: assignedTo,
    dueAt: dueAt,
    completedAt: completedAt,
  );
}

void main() {
  final now = DateTime(2026, 12, 15, 10);

  test('counts tasks by status', () {
    final summary = DashboardSummary.from(
      available: [
        _task('A1', TaskStatus.open, assignedTo: null),
        _task('A2', TaskStatus.open, assignedTo: null),
      ],
      mine: [
        _task('M1', TaskStatus.assigned),
        _task('M2', TaskStatus.assigned),
        _task('M3', TaskStatus.rework),
        _task('M4', TaskStatus.completed, completedAt: DateTime(2026, 12, 2)),
        _task('M5', TaskStatus.completed, completedAt: DateTime(2026, 11, 28)),
      ],
      now: now,
    );

    expect(summary.availableCount, 2);
    expect(summary.inProgressCount, 2);
    expect(summary.reopenedCount, 1);
    expect(summary.doneThisMonthCount, 1);
  });

  test('late assigned task and stored overdue task need attention', () {
    final summary = DashboardSummary.from(
      available: const [],
      mine: [
        _task('LATE', TaskStatus.assigned, dueAt: DateTime(2026, 12, 14)),
        _task('FLAGGED', TaskStatus.overdue, dueAt: DateTime(2026, 12, 10)),
        _task('OK', TaskStatus.assigned, dueAt: DateTime(2026, 12, 20)),
      ],
      now: now,
    );

    expect(summary.needsAttention.map((t) => t.id), ['FLAGGED', 'LATE']);
    expect(summary.activeTasks.map((t) => t.id), ['OK']);
  });

  test('pending review task is never overdue', () {
    final task =
        _task('P', TaskStatus.pendingReview, dueAt: DateTime(2026, 12, 1));
    expect(task.isOverdueAt(now), isFalse);
  });

  test('unassigned unfinished task is available', () {
    expect(_task('X', TaskStatus.open, assignedTo: null).isAvailable, isTrue);
    expect(_task('Y', TaskStatus.assigned).isAvailable, isFalse);
  });

  test('task due within 24 hours needs attention', () {
    final summary = DashboardSummary.from(
      available: const [],
      mine: [
        _task('SOON', TaskStatus.assigned, dueAt: DateTime(2026, 12, 16, 8)),
        _task('LATER', TaskStatus.assigned, dueAt: DateTime(2026, 12, 18)),
      ],
      now: now,
    );

    expect(summary.needsAttention.map((t) => t.id), ['SOON']);
    expect(summary.activeTasks.map((t) => t.id), ['LATER']);
  });
}
