import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/app_notification.dart';

class NotificationService {
  NotificationService({SupabaseClient? client})
      : _db = client ?? Supabase.instance.client;

  final SupabaseClient _db;

  Stream<List<AppNotification>> watchNotifications(String userId) {
    return _db
        .from('notifications')
        .stream(primaryKey: ['notification_id'])
        .eq('recipient_id', userId)
        .order('created_at', ascending: false)
        .map((rows) => rows.map(AppNotification.fromMap).toList());
  }

  Future<void> markRead(String notificationId) async {
    await _db
        .from('notifications')
        .update({'is_read': true}).eq('notification_id', notificationId);
  }

  Future<void> markAllRead(String userId) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('recipient_id', userId)
        .eq('is_read', false);
  }

  Future<String?> findTaskIdForReport(String reportId) async {
    final row = await _db
        .from('tasks')
        .select('task_id')
        .eq('report_id', reportId)
        .maybeSingle();
    return row?['task_id'] as String?;
  }
}
