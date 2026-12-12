import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../admin/repositories/admin_data_entity.dart';
import '../../admin/views/review/pending_report_detail_screen.dart';
import '../../admin/views/review/pending_task_detail_screen.dart';
import '../../admin/views/task_detail_screen.dart';
import '../../maintenance/views/task_detail_page.dart';
import '../../maintenance/services/task_service.dart';
import '../models/app_user.dart';
import '../../admin/models/task.dart';
import 'supabase_auth_service.dart';

final navigatorKey = GlobalKey<NavigatorState>();
String? pendingTaskId;
String? pendingReportId;
Future<void> Function(String reportId)? openReporterReport;

Future<void> markPushRead(String? id) async {
  if (id == null) return;
  try {
    await Supabase.instance.client
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', id);
  } catch (_) {}
}

Future<void> openPush(Map<String, dynamic> data) async {
  markPushRead(data['notification_id'] as String?);
  final taskId = data['task_id'] as String?;
  final reportId = data['report_id'] as String?;
  if (taskId != null) return openTask(taskId);
  if (reportId == null) return;
  final reporterOpen = openReporterReport;
  if (reporterOpen != null) return reporterOpen(reportId);
  await openAdminReport(reportId);
}

Future<void> openAdminReport(String id) async {
  try {
    final report = await AdminDataEntity.report(id);
    navigatorKey.currentState?.push(
      MaterialPageRoute(
        builder: (_) => PendingReportDetailScreen(report: report),
      ),
    );
  } catch (_) {}
}

Future<void> openTask(String? id) async {
  if (id == null) return;
  try {
    final email = SupabaseAuthService.instance.currentUser?.email;
    final user = email == null ? null : await AdminDataEntity.userByEmail(email);
    if (user?.role == UserRole.student || user?.role == UserRole.staff) return;
    if (user?.role == UserRole.maintenance) {
      navigatorKey.currentState?.push(
        MaterialPageRoute(
          builder: (_) => TaskDetailPage(
            taskId: id,
            userId: user!.userId,
            taskService: TaskService(),
          ),
        ),
      );
      return;
    }
    final task = await AdminDataEntity.task(id);
    final page = task.status == TaskStatus.pendingReview
        ? PendingTaskDetailScreen(task: task)
        : TaskDetailScreen(task: task);
    navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => page));
  } catch (_) {}
}

const _foregroundChannel = AndroidNotificationDetails(
  'push',
  'Push notifications',
  importance: Importance.high,
  priority: Priority.high,
);

Future<void> setupFcm() async {
  final messaging = FirebaseMessaging.instance;
  await messaging.requestPermission();
  await _showForegroundPushes(messaging);
  messaging.onTokenRefresh.listen(_saveToken);
  FirebaseMessaging.onMessageOpenedApp.listen((m) => openPush(m.data));
  final initial = (await messaging.getInitialMessage())?.data;
  markPushRead(initial?['notification_id'] as String?);
  pendingTaskId = initial?['task_id'] as String?;
  pendingReportId = initial?['report_id'] as String?;
  SupabaseAuthService.instance.authStateChanges.listen((state) async {
    if (state.session == null) return;
    final token = await messaging.getToken();
    if (token != null) await _saveToken(token);
  });
}

Future<void> _showForegroundPushes(FirebaseMessaging messaging) async {
  await messaging.setForegroundNotificationPresentationOptions(
    alert: true,
    badge: true,
    sound: true,
  );
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final plugin = FlutterLocalNotificationsPlugin();
  await plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
    onDidReceiveNotificationResponse: (response) {
      final raw = response.payload;
      if (raw != null) openPush(jsonDecode(raw) as Map<String, dynamic>);
    },
  );
  FirebaseMessaging.onMessage.listen((message) {
    final n = message.notification;
    if (n == null) return;
    plugin.show(
      id: message.hashCode,
      title: n.title,
      body: n.body,
      notificationDetails: const NotificationDetails(
        android: _foregroundChannel,
      ),
      payload: jsonEncode(message.data),
    );
  });
}

Future<void> _saveToken(String token) async {
  final uid = SupabaseAuthService.instance.currentUser?.id;
  if (uid == null) return;
  await Supabase.instance.client
      .from('users')
      .update({'fcm_token': token})
      .eq('auth_id', uid);
}
