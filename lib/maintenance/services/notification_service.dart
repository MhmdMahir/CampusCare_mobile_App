import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';

class NotificationService {
  NotificationService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  static const _timeout = Duration(seconds: 15);
  static const pageSize = 50;

  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _db
        .from('notifications')
        .stream(primaryKey: ['notification_id'])
        .eq('recipient_id', userId)
        .order('created_at', ascending: false)
        .limit(pageSize)
        .map((rows) => rows.map(AppNotification.fromMap).toList());
  }

  Stream<void> watchChanges(String userId) {
    return _db
        .from('notifications')
        .stream(primaryKey: ['notification_id'])
        .eq('recipient_id', userId)
        .map((_) {});
  }

  Future<List<Map<String, dynamic>>> fetchNotificationRows(String userId) {
    return _db
        .from('notifications')
        .select(
            'notification_id, recipient_id, report_id, type, message, is_read, created_at')
        .eq('recipient_id', userId)
        .order('created_at', ascending: false)
        .limit(pageSize)
        .timeout(_timeout);
  }

  Future<void> markRead(String notificationId) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', notificationId)
        .timeout(_timeout);
  }

  Future<void> markAllRead(String userId) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', userId)
        .eq('is_read', false)
        .timeout(_timeout);
  }

  Future<String?> findTaskIdForReport(String reportId) async {
    final row = await _db
        .from('tasks')
        .select('task_id')
        .eq('report_id', reportId)
        .maybeSingle()
        .timeout(_timeout);
    return row?['task_id'] as String?;
  }
}
