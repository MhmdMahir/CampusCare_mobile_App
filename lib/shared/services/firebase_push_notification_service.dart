import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../admin/repositories/repositories.dart';
import '../../admin/screens/review/pending_task_detail_screen.dart';
import '../../admin/screens/task_detail_screen.dart';
import '../../maintenance/pages/task_detail_page.dart';
import '../../maintenance/services/task_service.dart';
import '../models/app_user.dart';
import '../models/task.dart';
import 'supabase_auth_service.dart';

final navigatorKey = GlobalKey<NavigatorState>();
String? pendingTaskId;

Future<void> openTask(String? id) async {
  if (id == null) return;
  try {
    final email = SupabaseAuthService.instance.currentUser?.email;
    final user = email == null ? null : await Repos.users.getByEmail(email);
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
    final task = await Repos.tasks.getById(id);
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
  FirebaseMessaging.onMessageOpenedApp.listen(
    (message) => openTask(message.data['task_id'] as String?),
  );
  pendingTaskId =
      (await messaging.getInitialMessage())?.data['task_id'] as String?;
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
    onDidReceiveNotificationResponse: (response) => openTask(response.payload),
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
      payload: message.data['task_id'] as String?,
    );
  });
}

Future<void> pushNotification({
  UserRole? role,
  List<String>? recipientIds,
  required String title,
  required String body,
  String? taskId,
}) async {
  try {
    final db = Supabase.instance.client;
    final authIds = <Object>{};
    if (role != null) {
      await db.rpc(
        'push_to_role',
        params: {
          'p_role': role.name,
          'p_title': title,
          'p_body': body,
          if (taskId != null) 'p_task_id': taskId,
        },
      );
    }
    if (recipientIds != null && recipientIds.isNotEmpty) {
      final rows = await db
          .from('users')
          .select('auth_id')
          .inFilter('user_id', recipientIds);
      authIds.addAll(_authIds(rows));
    }
    if (authIds.isEmpty) return;
    await db.from('push_notifications').insert([
      for (final id in authIds)
        {
          'user_id': id,
          'title': title,
          'body': body,
          if (taskId != null) 'task_id': taskId,
        },
    ]);
  } catch (_) {}
}

Iterable<Object> _authIds(List<Map<String, dynamic>> rows) => [
  for (final r in rows)
    if (r['auth_id'] != null) r['auth_id'],
];

Future<void> _saveToken(String token) async {
  final uid = SupabaseAuthService.instance.currentUser?.id;
  if (uid == null) return;
  await Supabase.instance.client
      .from('users')
      .update({'fcm_token': token})
      .eq('auth_id', uid);
}
