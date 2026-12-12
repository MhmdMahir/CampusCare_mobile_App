import 'package:flutter/material.dart';

import '../models/app_notification.dart';
import '../utils/date_format.dart';
import '../utils/errors.dart';
import '../view_models/notifications_view_model.dart';
import '../widgets/error_banner.dart';
import '../widgets/message_view.dart';
import '../widgets/pullable_message.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({
    super.key,
    required this.viewModel,
    required this.onOpenTask,
    this.showBack = false,
  });

  final NotificationsViewModel viewModel;
  final Future<void> Function(String taskId) onOpenTask;
  final bool showBack;

  void _showMessage(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _markAllRead(BuildContext context) async {
    try {
      await viewModel.markAllRead();
    } catch (error) {
      logError('MarkAllRead', error);
      if (context.mounted) _showMessage(context, friendlyError(error));
    }
  }

  Future<void> _open(BuildContext context, AppNotification notification) async {
    try {
      final taskId = await viewModel.open(notification);
      if (taskId != null) await onOpenTask(taskId);
    } catch (error) {
      logError('OpenNotification', error);
      if (context.mounted) _showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: viewModel,
          builder: (context, _) {
            if (!viewModel.hasLoaded) {
              if (viewModel.error != null) {
                return MessageView(
                  icon: Icons.cloud_off,
                  title: 'Could not load notifications',
                  message: viewModel.error!,
                  actionLabel: 'Try again',
                  onAction: viewModel.retry,
                );
              }
              return const Center(child: CircularProgressIndicator());
            }

            final items = viewModel.items;
            final unread = viewModel.unreadCount;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(showBack ? 8 : 16, 24, 8, 8),
                  child: Row(
                    children: [
                      if (showBack) const BackButton(),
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
                          onPressed: () => _markAllRead(context),
                          child: const Text('Mark all read'),
                        ),
                    ],
                  ),
                ),
                if (viewModel.error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: ErrorBanner(
                      message: viewModel.error!,
                      onRetry: viewModel.retry,
                    ),
                  ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: viewModel.refresh,
                    child: items.isEmpty
                        ? const PullableMessage(
                            child: MessageView(
                              icon: Icons.notifications_none,
                              title: 'You\'re all caught up',
                              message: 'New tasks and review results will '
                                  'show up here.',
                            ),
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const Divider(height: 1),
                            itemBuilder: (context, index) => _NotificationTile(
                              notification: items[index],
                              onTap: () => _open(context, items[index]),
                            ),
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
