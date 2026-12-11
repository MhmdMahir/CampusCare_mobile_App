import 'maintenance_task.dart';

enum TaskTab { available, mine }

enum MyTaskFilter {
  all('All'),
  inProgress('In progress'),
  reopened('Reopened'),
  overdue('Overdue'),
  pending('Pending'),
  completed('Completed');

  const MyTaskFilter(this.label);

  final String label;

  bool matches(MaintenanceTask task, DateTime now) {
    switch (this) {
      case MyTaskFilter.all:
        return true;
      case MyTaskFilter.inProgress:
        return task.status == TaskStatus.assigned;
      case MyTaskFilter.reopened:
        return task.status == TaskStatus.rework;
      case MyTaskFilter.overdue:
        return task.isOverdueAt(now);
      case MyTaskFilter.pending:
        return task.status == TaskStatus.pendingReview;
      case MyTaskFilter.completed:
        return task.status == TaskStatus.completed;
    }
  }
}

class TaskFilters {
  static bool matchesQuery(MaintenanceTask task, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [task.shortId, task.title, task.venueName, task.categoryName]
        .any((field) => field.toLowerCase().contains(q));
  }

  static List<MaintenanceTask> available(
    List<MaintenanceTask> tasks, {
    String query = '',
    String? category,
  }) {
    return tasks
        .where((t) =>
            t.isAvailable &&
            matchesQuery(t, query) &&
            (category == null || t.categoryName == category))
        .toList()
      ..sort(_byPriorityThenDue);
  }

  static List<MaintenanceTask> mine(
    List<MaintenanceTask> tasks, {
    required String userId,
    String query = '',
    MyTaskFilter filter = MyTaskFilter.all,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    return tasks
        .where((t) =>
            t.assignedTo == userId &&
            matchesQuery(t, query) &&
            filter.matches(t, today))
        .toList()
      ..sort(_activeFirst);
  }

  static int _priorityRank(String priority) {
    switch (priority) {
      case 'high':
        return 0;
      case 'medium':
        return 1;
      case 'low':
        return 2;
      default:
        return 3;
    }
  }

  static int _byDue(MaintenanceTask a, MaintenanceTask b) {
    if (a.dueAt == null && b.dueAt == null) return 0;
    if (a.dueAt == null) return 1;
    if (b.dueAt == null) return -1;
    return a.dueAt!.compareTo(b.dueAt!);
  }

  static int _byPriorityThenDue(MaintenanceTask a, MaintenanceTask b) {
    final byPriority =
        _priorityRank(a.priority).compareTo(_priorityRank(b.priority));
    return byPriority != 0 ? byPriority : _byDue(a, b);
  }

  static int _activeFirst(MaintenanceTask a, MaintenanceTask b) {
    final aDone = a.status == TaskStatus.completed;
    final bDone = b.status == TaskStatus.completed;
    if (aDone != bDone) return aDone ? 1 : -1;
    if (aDone) {
      final aAt = a.completedAt ?? DateTime(0);
      final bAt = b.completedAt ?? DateTime(0);
      return bAt.compareTo(aAt);
    }
    return _byDue(a, b);
  }
}
