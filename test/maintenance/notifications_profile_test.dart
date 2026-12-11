import 'package:flutter_test/flutter_test.dart';
import 'package:campus_care_app/maintenance/models/app_notification.dart';
import 'package:campus_care_app/maintenance/models/user_profile.dart';
import 'package:campus_care_app/maintenance/utils/date_format.dart';

AppNotification _notification(String type, {bool isRead = false}) {
  return AppNotification(
    id: type,
    type: type,
    message: '',
    isRead: isRead,
  );
}

void main() {
  test('notification kind is worked out from its type', () {
    expect(_notification('taskCreated').kind, NotificationKind.newTask);
    expect(_notification('submissionRejected').kind, NotificationKind.rework);
    expect(_notification('submissionApproved').kind, NotificationKind.approved);
    expect(_notification('taskOverdue').kind, NotificationKind.due);
    expect(_notification('somethingElse').kind, NotificationKind.other);
  });

  test('unread count ignores read notifications', () {
    final items = [
      _notification('a'),
      _notification('b', isRead: true),
      _notification('c'),
    ];
    expect(AppNotification.unreadCount(items), 2);
  });

  test('notification reads a database row', () {
    final n = AppNotification.fromMap({
      'notification_id': 'n1',
      'type': 'taskCreated',
      'message': 'New task: Wobbly chair',
      'is_read': false,
      'report_id': 'r1',
      'created_at': '2026-12-09T06:00:00+00:00',
    });
    expect(n.message, 'New task: Wobbly chair');
    expect(n.reportId, 'r1');
    expect(n.createdAt, isNotNull);
  });

  test('time ago text', () {
    final now = DateTime(2026, 12, 9, 12);
    expect(formatTimeAgo(now.subtract(const Duration(seconds: 20)), now: now),
        'Just now');
    expect(formatTimeAgo(now.subtract(const Duration(minutes: 5)), now: now),
        '5m ago');
    expect(formatTimeAgo(now.subtract(const Duration(hours: 3)), now: now),
        '3h ago');
    expect(formatTimeAgo(DateTime(2026, 11, 20), now: now), '20 Nov 2026');
  });

  test('profile initials and role label', () {
    const profile = UserProfile(
      userId: 'M-00001',
      name: 'Test Worker',
      email: 'x@tarc.edu.my',
      role: 'maintenance',
    );
    expect(profile.initials, 'TW');
    expect(profile.roleLabel, 'Maintenance');
  });
}
