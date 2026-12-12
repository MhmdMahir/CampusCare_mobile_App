class TaskStatus {
  static const open = 'open';
  static const assigned = 'assigned';
  static const pendingReview = 'pending_review';
  static const rework = 'rework';
  static const overdue = 'overdue';
  static const completed = 'completed';

  static String label(String status) {
    switch (status) {
      case open:
        return 'Available';
      case assigned:
        return 'In progress';
      case pendingReview:
        return 'Pending review';
      case rework:
        return 'Reopened';
      case overdue:
        return 'Overdue';
      case completed:
        return 'Completed';
      default:
        return status;
    }
  }
}

enum TaskSyncState { synced, waiting, failed }

class MaintenanceTask {
  const MaintenanceTask({
    required this.id,
    required this.reportId,
    required this.title,
    required this.venueName,
    required this.categoryName,
    required this.instructions,
    required this.priority,
    required this.status,
    this.description = '',
    this.photoUrl,
    this.assignedTo,
    this.dueAt,
    this.createdAt,
    this.completedAt,
    this.latitude,
    this.longitude,
    this.syncState = TaskSyncState.synced,
    this.syncError,
  });

  final String id;
  final String reportId;
  final String title;
  final String venueName;
  final String categoryName;
  final String instructions;
  final String priority;
  final String status;
  final String description;
  final String? photoUrl;
  final String? assignedTo;
  final DateTime? dueAt;
  final DateTime? createdAt;
  final DateTime? completedAt;
  final double? latitude;
  final double? longitude;
  final TaskSyncState syncState;
  final String? syncError;

  factory MaintenanceTask.fromMap(Map<String, dynamic> row) {
    final report = row['report'] as Map<String, dynamic>? ?? const {};
    final venue = report['venue'] as Map<String, dynamic>? ?? const {};
    final category = report['category'] as Map<String, dynamic>? ?? const {};

    return MaintenanceTask(
      id: row['task_id'] as String,
      reportId: row['report_id'] as String? ?? '',
      title: report['title'] as String? ?? '',
      description: report['description'] as String? ?? '',
      photoUrl: report['photo_url'] as String?,
      venueName: _venueLabel(venue),
      latitude: (venue['latitude'] as num?)?.toDouble(),
      longitude: (venue['longitude'] as num?)?.toDouble(),
      categoryName: category['name'] as String? ?? '',
      instructions: row['description'] as String? ?? '',
      priority: row['priority'] as String? ?? 'medium',
      status: row['status'] as String? ?? TaskStatus.open,
      assignedTo: row['assigned_to'] as String?,
      dueAt: _toDate(row['due_date']),
      createdAt: _toDate(row['created_at']),
      completedAt: _toDate(row['completed_at']),
    );
  }

  static String _venueLabel(Map<String, dynamic> venue) {
    final parts = [venue['building'], venue['room_code'] ?? venue['floor']]
        .whereType<String>()
        .where((p) => p.isNotEmpty);
    return parts.join(' · ');
  }

  static DateTime? _toDate(dynamic value) {
    if (value is String) return DateTime.tryParse(value)?.toLocal();
    return null;
  }

  MaintenanceTask withSync(TaskSyncState state, {String? error}) {
    return MaintenanceTask(
      id: id,
      reportId: reportId,
      title: title,
      venueName: venueName,
      categoryName: categoryName,
      instructions: instructions,
      priority: priority,
      status: status,
      description: description,
      photoUrl: photoUrl,
      assignedTo: assignedTo,
      dueAt: dueAt,
      createdAt: createdAt,
      completedAt: completedAt,
      latitude: latitude,
      longitude: longitude,
      syncState: state,
      syncError: error,
    );
  }

  String? get syncLabel => switch (syncState) {
        TaskSyncState.synced => null,
        TaskSyncState.waiting => 'Waiting to sync',
        TaskSyncState.failed => 'Not sent',
      };

  String get shortId {
    final compact = id.replaceAll('-', '').toUpperCase();
    return 'T-${compact.length > 6 ? compact.substring(compact.length - 6) : compact}';
  }

  String get priorityLabel => priority.isEmpty
      ? ''
      : '${priority[0].toUpperCase()}${priority.substring(1)}';

  bool get isAvailable =>
      assignedTo == null && status != TaskStatus.completed;

  bool isOverdueAt(DateTime now) {
    if (status == TaskStatus.overdue) return true;
    if (dueAt == null) return false;
    if (status == TaskStatus.completed || status == TaskStatus.pendingReview) {
      return false;
    }
    return now.isAfter(dueAt!);
  }

  bool get isOverdue => isOverdueAt(DateTime.now());

  bool isDueSoonAt(DateTime now, {Duration within = const Duration(hours: 24)}) {
    if (dueAt == null || isOverdueAt(now)) return false;
    if (status != TaskStatus.assigned && status != TaskStatus.rework) {
      return false;
    }
    return !dueAt!.isAfter(now.add(within));
  }

  bool get isDueSoon => isDueSoonAt(DateTime.now());
}
