import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/maintenance_task.dart';
import 'package:campus_care_app/maintenance/models/task_filter.dart';

MaintenanceTask _task(
  String id,
  String status, {
  String? assignedTo,
  String title = '',
  String venue = '',
  String category = '',
  String priority = 'medium',
  DateTime? dueAt,
  DateTime? completedAt,
}) {
  return MaintenanceTask(
    id: id,
    reportId: '',
    title: title,
    venueName: venue,
    categoryName: category,
    instructions: '',
    priority: priority,
    status: status,
    assignedTo: assignedTo,
    dueAt: dueAt,
    completedAt: completedAt,
  );
}

void main() {
  final now = DateTime(2026, 12, 15, 10);

  group('available', () {
    final tasks = [
      _task('a1', TaskStatus.open,
          title: 'Wobbly chair', category: 'Furniture', priority: 'low'),
      _task('a2', TaskStatus.open,
          title: 'Aircon dripping', category: 'Air-cond', priority: 'high'),
      _task('a3', TaskStatus.open,
          title: 'Broken fan', venue: 'Block D · D201', category: 'Electrical'),
      _task('m1', TaskStatus.assigned, assignedTo: 'me', title: 'Mine'),
    ];

    test('only unassigned tasks, high priority first', () {
      final result = TaskFilters.available(tasks);
      expect(result.map((t) => t.id), ['a2', 'a3', 'a1']);
    });

    test('filters by category', () {
      final result = TaskFilters.available(tasks, category: 'Furniture');
      expect(result.map((t) => t.id), ['a1']);
    });

    test('search matches title and venue, ignoring case', () {
      expect(TaskFilters.available(tasks, query: 'AIRCON').map((t) => t.id),
          ['a2']);
      expect(TaskFilters.available(tasks, query: 'd201').map((t) => t.id),
          ['a3']);
    });
  });

  group('mine', () {
    final tasks = [
      _task('done', TaskStatus.completed,
          assignedTo: 'me', completedAt: DateTime(2026, 12, 10)),
      _task('late', TaskStatus.assigned,
          assignedTo: 'me', dueAt: DateTime(2026, 12, 14)),
      _task('soon', TaskStatus.assigned,
          assignedTo: 'me', dueAt: DateTime(2026, 12, 20)),
      _task('redo', TaskStatus.rework,
          assignedTo: 'me', dueAt: DateTime(2026, 12, 18)),
      _task('other', TaskStatus.assigned, assignedTo: 'someone-else'),
    ];

    test('only my tasks, active by due date, completed last', () {
      final result = TaskFilters.mine(tasks, userId: 'me', now: now);
      expect(result.map((t) => t.id), ['late', 'redo', 'soon', 'done']);
    });

    test('status filters', () {
      List<String> ids(MyTaskFilter f) => TaskFilters.mine(tasks,
              userId: 'me', filter: f, now: now)
          .map((t) => t.id)
          .toList();

      expect(ids(MyTaskFilter.inProgress), ['late', 'soon']);
      expect(ids(MyTaskFilter.reopened), ['redo']);
      expect(ids(MyTaskFilter.overdue), ['late']);
      expect(ids(MyTaskFilter.completed), ['done']);
    });
  });
}
