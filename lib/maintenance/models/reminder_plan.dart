import '../utils/date_format.dart';
import 'maintenance_task.dart';

class ReminderPlan {
  const ReminderPlan({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final DateTime at;
  final String title;
  final String body;
}

class ReminderPlanner {
  static const leadTime = Duration(hours: 24);

  static List<ReminderPlan> plan(
    List<MaintenanceTask> tasks, {
    required String userId,
    required DateTime now,
  }) {
    final plans = <ReminderPlan>[];
    for (final task in tasks) {
      final due = task.dueAt;
      if (due == null || task.assignedTo != userId) continue;
      if (task.status != TaskStatus.assigned &&
          task.status != TaskStatus.rework) {
        continue;
      }

      final base = baseId(task.id);
      final dayBefore = due.subtract(leadTime);
      if (dayBefore.isAfter(now)) {
        plans.add(ReminderPlan(
          id: base,
          at: dayBefore,
          title: 'Task due tomorrow',
          body: '${task.shortId} ${task.title} is due ${formatDateTime(due)}.',
        ));
      }
      if (due.isAfter(now)) {
        plans.add(ReminderPlan(
          id: base + 1,
          at: due,
          title: 'Task is now overdue',
          body: '${task.shortId} ${task.title} has passed its due date.',
        ));
      }
    }
    return plans;
  }

  static int baseId(String taskId) {
    var hash = 0x811c9dc5;
    for (final unit in taskId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xffffffff;
    }
    return (hash & 0x1fffffff) * 2;
  }
}
