import '../../shared/models/model_utils.dart';

enum NotificationType {
  newReport,
  reportInvalid,
  taskCreated,
  completionSubmitted,
  taskRework,
  reportResolved,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.recipientId,
    this.reportId,
    required this.type,
    required this.message,
    this.isRead = false,
    required this.createdAt,
  });

  final String id;
  final String recipientId;
  final String? reportId;
  final NotificationType type;
  final String message;
  final bool isRead;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
    'notification_id': id,
    'recipient_id': recipientId,
    'report_id': reportId,
    'type': type.name,
    'message': message,
    'is_read': isRead ? 1 : 0,
    'created_at': createdAt.toUtc().toIso8601String(),
  };

  factory AppNotification.fromMap(Map<String, Object?> m) => AppNotification(
    id: m['notification_id'] as String,
    recipientId: m['recipient_id'] as String,
    reportId: m['report_id'] as String?,
    type: NotificationType.values.byName(m['type'] as String),
    message: m['message'] as String,
    isRead: dbBool(m['is_read']),
    createdAt: DateTime.parse(m['created_at'] as String),
  );

  @override
  String toString() =>
      'AppNotification{id: $id, type: ${type.name}, to: $recipientId}';
}
