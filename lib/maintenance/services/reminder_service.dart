import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/maintenance_task.dart';
import '../models/reminder_plan.dart';

class ReminderService {
  ReminderService({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  bool _ready = false;

  static const _testId = 1;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'task_due',
      'Task due dates',
      channelDescription: 'Reminders before a claimed task is due',
      importance: Importance.high,
      priority: Priority.high,
    ),
    iOS: DarwinNotificationDetails(),
    macOS: DarwinNotificationDetails(),
  );

  static bool get isSupported {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  bool get isReady => _ready;

  Future<void> init() async {
    if (_ready || !isSupported) return;
    tz_data.initializeTimeZones();
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      iOS: DarwinInitializationSettings(),
      macOS: DarwinInitializationSettings(),
    );
    await _plugin.initialize(settings: settings);
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    _ready = true;
  }

  Future<void> sync(List<MaintenanceTask> tasks, {required String userId}) async {
    if (!_ready) return;
    final plans =
        ReminderPlanner.plan(tasks, userId: userId, now: DateTime.now());
    final wanted = plans.map((p) => p.id).toSet();

    final pending = await _plugin.pendingNotificationRequests();
    for (final request in pending) {
      if (request.id != _testId && !wanted.contains(request.id)) {
        await _plugin.cancel(id: request.id);
      }
    }

    for (final plan in plans) {
      await _schedule(plan.id, plan.at, plan.title, plan.body);
    }
  }

  Future<void> sendTestReminder() async {
    if (!_ready) return;
    await _schedule(
      _testId,
      DateTime.now().add(const Duration(seconds: 10)),
      'Test reminder',
      'Due-date reminders are working.',
    );
  }

  Future<void> _schedule(int id, DateTime at, String title, String body) {
    return _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tz.TZDateTime.from(at.toUtc(), tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }
}
