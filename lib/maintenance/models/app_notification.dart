class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.message,
    required this.isRead,
    this.reportId,
    this.createdAt,
  });

  final String id;
  final String type;
  final String message;
  final bool isRead;
  final String? reportId;
  final DateTime? createdAt;

  factory AppNotification.fromMap(Map<String, dynamic> row) {
    final created = row['created_at'];
    return AppNotification(
      id: row['notification_id'] as String,
      type: row['type'] as String? ?? '',
      message: row['message'] as String? ?? '',
      isRead: row['is_read'] as bool? ?? false,
      reportId: row['report_id'] as String?,
      createdAt:
          created is String ? DateTime.tryParse(created)?.toLocal() : null,
    );
  }

  NotificationKind get kind {
    final t = type.toLowerCase();
    if (t.contains('reject') || t.contains('rework') || t.contains('reopen')) {
      return NotificationKind.rework;
    }
    if (t.contains('approv') || t.contains('complet') || t.contains('resolv')) {
      return NotificationKind.approved;
    }
    if (t.contains('due') || t.contains('overdue')) {
      return NotificationKind.due;
    }
    if (t.contains('task')) return NotificationKind.newTask;
    return NotificationKind.other;
  }

  static int unreadCount(List<AppNotification> items) =>
      items.where((n) => !n.isRead).length;
}

enum NotificationKind { newTask, rework, approved, due, other }
