import 'package:flutter/material.dart';

import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../utils/date_format.dart';
import '../widgets/message_view.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({
    super.key,
    required this.userId,
    required this.notificationService,
    required this.onOpenTask,
  });

  final String userId;
  final NotificationService notificationService;
  final Future<void> Function(String taskId) onOpenTask;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late final Stream<List<AppNotification>> _stream;

  @override
  void initState() {
    super.initState();
    _stream = widget.notificationService.watchNotifications(widget.userId);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _markAllRead() async {
    try {
      await widget.notificationService.markAllRead(widget.userId);
    } catch (error) {
      if (mounted) _showMessage('Could not update notifications. $error');
    }
  }

  Future<void> _open(AppNotification notification) async {
    try {
      if (!notification.isRead) {
        await widget.notificationService.markRead(notification.id);
      }
      final reportId = notification.reportId;
      if (reportId == null) return;
      final taskId =
          await widget.notificationService.findTaskIdForReport(reportId);
      if (!mounted) return;
      if (taskId == null) {
        _showMessage('This task is no longer available.');
        return;
      }
      await widget.onOpenTask(taskId);
    } catch (error) {
      if (mounted) _showMessage('Could not open this notification. $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<AppNotification>>(
          stream: _stream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return MessageView(
                icon: Icons.cloud_off,
                title: 'Could not load notifications',
                message: '${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items = snapshot.data!;
            final unread = AppNotification.unreadCount(items);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 24, 8, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          unread > 0
                              ? 'Notifications ($unread)'
                              : 'Notifications',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ),
                      if (unread > 0)
                        TextButton(
                          onPressed: _markAllRead,
                          child: const Text('Mark all read'),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: items.isEmpty
                      ? const MessageView(
                          icon: Icons.notifications_none,
                          title: 'You\'re all caught up',
                          message: 'New tasks and review results will '
                              'show up here.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          itemCount: items.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 1),
                          itemBuilder: (context, index) => _NotificationTile(
                            notification: items[index],
                            onTap: () => _open(items[index]),
                          ),
                        ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.notification, required this.onTap});

  final AppNotification notification;
  final VoidCallback onTap;

  IconData get _icon {
    switch (notification.kind) {
      case NotificationKind.newTask:
        return Icons.add_task;
      case NotificationKind.rework:
        return Icons.replay;
      case NotificationKind.approved:
        return Icons.check_circle_outline;
      case NotificationKind.due:
        return Icons.schedule;
      case NotificationKind.other:
        return Icons.notifications_none;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final unread = !notification.isRead;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: unread
                    ? scheme.primaryContainer
                    : scheme.surfaceContainerHigh,
                shape: BoxShape.circle,
              ),
              child: Icon(_icon, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    notification.message,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      fontWeight: unread ? FontWeight.w600 : FontWeight.normal,
                    ),
                  ),
                  if (notification.createdAt != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      formatTimeAgo(notification.createdAt!),
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (unread)
              Container(
                width: 8,
                height: 8,
                margin: const EdgeInsets.only(top: 8, left: 8),
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            if (notification.reportId != null)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Icon(Icons.chevron_right),
              ),
          ],
        ),
      ),
    );
  }
}
