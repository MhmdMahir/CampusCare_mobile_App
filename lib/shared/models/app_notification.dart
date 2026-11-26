import 'app_user.dart';

/// The "Notify …" steps in the swimlane's System lane.
enum NotificationType {
  newReport, // → admin: a report was submitted
  reportInvalid, // → reporter: report rejected, with reason
  taskCreated, // → maintenance + reporter: report approved, task opened
  completionSubmitted, // → admin: task waiting for review
  taskRework, // → maintenance: completion rejected, redo
  reportResolved, // → reporter: task completed, report resolved
}

/// An in-app notification. Sent either to one user ([recipientEmail])
/// or to everyone with a role ([recipientRole]), e.g. all admins.
///
/// Named AppNotification because Flutter already has a `Notification` class.
class AppNotification {
  const AppNotification({
    this.id,
    required this.type,
    this.recipientEmail,
    this.recipientRole,
    required this.message,
    this.reportId,
    this.taskId,
    required this.createdAt,
    this.read = false,
  }) : assert(recipientEmail != null || recipientRole != null);

  final int? id; // null until saved
  final NotificationType type;
  final String? recipientEmail;
  final UserRole? recipientRole;
  final String message;
  final String? reportId;
  final String? taskId;
  final DateTime createdAt;
  final bool read;

  Map<String, Object?> toMap() => {
    'id': id,
    'type': type.name,
    'recipient_email': recipientEmail,
    'recipient_role': recipientRole?.name,
    'message': message,
    'report_id': reportId,
    'task_id': taskId,
    'created_at': createdAt.toIso8601String(),
    'read': read ? 1 : 0, // SQLite has no bool type
  };

  factory AppNotification.fromMap(Map<String, Object?> m) => AppNotification(
    id: m['id'] as int?,
    type: NotificationType.values.byName(m['type'] as String),
    recipientEmail: m['recipient_email'] as String?,
    recipientRole: m['recipient_role'] == null
        ? null
        : UserRole.values.byName(m['recipient_role'] as String),
    message: m['message'] as String,
    reportId: m['report_id'] as String?,
    taskId: m['task_id'] as String?,
    createdAt: DateTime.parse(m['created_at'] as String),
    read: m['read'] == 1,
  );

  @override
  String toString() =>
      'AppNotification{id: $id, type: ${type.name}, to: ${recipientEmail ?? recipientRole?.name}}';
}
