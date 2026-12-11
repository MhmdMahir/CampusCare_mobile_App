import 'maintenance_task.dart';

class DashboardSummary {
  const DashboardSummary({
    required this.availableCount,
    required this.inProgressCount,
    required this.reopenedCount,
    required this.doneThisMonthCount,
    required this.needsAttention,
    required this.activeTasks,
  });

  final int availableCount;
  final int inProgressCount;
  final int reopenedCount;
  final int doneThisMonthCount;
  final List<MaintenanceTask> needsAttention;
  final List<MaintenanceTask> activeTasks;

  factory DashboardSummary.from({
    required List<MaintenanceTask> available,
    required List<MaintenanceTask> mine,
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final monthStart = DateTime(today.year, today.month);

    final inProgress =
        mine.where((t) => t.status == TaskStatus.assigned).toList();
    final reopened = mine.where((t) => t.status == TaskStatus.rework).toList();
    final doneThisMonth = mine
        .where((t) =>
            t.status == TaskStatus.completed &&
            t.completedAt != null &&
            !t.completedAt!.isBefore(monthStart))
        .length;

    final attention = mine
        .where((t) =>
            t.status == TaskStatus.rework ||
            t.isOverdueAt(today) ||
            t.isDueSoonAt(today))
        .toList()
      ..sort(_byDueDate);
    final attentionIds = attention.map((t) => t.id).toSet();

    final active = inProgress
        .where((t) => !attentionIds.contains(t.id))
        .toList()
      ..sort(_byDueDate);

    return DashboardSummary(
      availableCount: available.length,
      inProgressCount: inProgress.length,
      reopenedCount: reopened.length,
      doneThisMonthCount: doneThisMonth,
      needsAttention: attention,
      activeTasks: active,
    );
  }

  static int _byDueDate(MaintenanceTask a, MaintenanceTask b) {
    if (a.dueAt == null && b.dueAt == null) return 0;
    if (a.dueAt == null) return 1;
    if (b.dueAt == null) return -1;
    return a.dueAt!.compareTo(b.dueAt!);
  }
}
