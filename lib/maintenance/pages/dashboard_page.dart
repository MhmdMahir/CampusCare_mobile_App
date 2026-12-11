import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../models/maintenance_task.dart';
import '../viewmodels/task_feed_view_model.dart';
import '../widgets/error_banner.dart';
import '../widgets/message_view.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.feed,
    required this.userName,
    this.onViewAll,
    this.onTaskTap,
  });

  final TaskFeedViewModel feed;
  final String userName;
  final VoidCallback? onViewAll;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: feed,
          builder: (context, _) {
            if (!feed.hasLoaded) {
              if (feed.error != null) {
                return MessageView(
                  icon: Icons.cloud_off,
                  title: 'Could not load your tasks',
                  message: feed.error!,
                  actionLabel: 'Try again',
                  onAction: feed.retry,
                );
              }
              return const Center(child: CircularProgressIndicator());
            }
            return RefreshIndicator(
              onRefresh: () async => feed.retry(),
              child: _DashboardContent(
                userName: userName,
                summary: feed.summary,
                error: feed.error,
                onRetry: feed.retry,
                onViewAll: onViewAll,
                onTaskTap: onTaskTap,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.userName,
    required this.summary,
    this.error,
    this.onRetry,
    this.onViewAll,
    this.onTaskTap,
  });

  final String userName;
  final DashboardSummary summary;
  final String? error;
  final VoidCallback? onRetry;
  final VoidCallback? onViewAll;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        if (error != null) ErrorBanner(message: error!, onRetry: onRetry),
        Text('Dashboard', style: textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(
          'Welcome, $userName',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 16),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            _StatCard(value: summary.availableCount, label: 'Available tasks'),
            _StatCard(value: summary.inProgressCount, label: 'In progress'),
            _StatCard(value: summary.reopenedCount, label: 'Reopened'),
            _StatCard(
                value: summary.doneThisMonthCount, label: 'Done this month'),
          ],
        ),
        const SizedBox(height: 24),
        const _SectionHeader(title: 'Needs attention'),
        if (summary.needsAttention.isEmpty)
          const _EmptyHint(text: 'Nothing needs attention right now.')
        else
          ...summary.needsAttention
              .take(5)
              .map((task) => _TaskTile(task: task, onTap: onTaskTap)),
        const SizedBox(height: 24),
        _SectionHeader(
          title: 'My active tasks',
          action: onViewAll == null
              ? null
              : TextButton(onPressed: onViewAll, child: const Text('View all')),
        ),
        if (summary.activeTasks.isEmpty)
          const _EmptyHint(
              text: 'No active tasks. Claim one from the Task List.')
        else
          ...summary.activeTasks
              .take(3)
              .map((task) => _TaskTile(task: task, onTap: onTaskTap)),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      color: theme.colorScheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('$value', style: theme.textTheme.headlineMedium),
            const SizedBox(height: 4),
            Text(label, style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class _EmptyHint extends StatelessWidget {
  const _EmptyHint({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        text,
        style: theme.textTheme.bodyMedium
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, this.onTap});

  final MaintenanceTask task;
  final void Function(MaintenanceTask task)? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textTheme = theme.textTheme;
    final overdue = task.isOverdue;

    return InkWell(
      onTap: onTap == null ? null : () => onTap!(task),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(task.venueName, style: textTheme.labelMedium),
                  Text(task.shortId, style: textTheme.titleMedium),
                  Text(
                    task.title,
                    style: textTheme.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(TaskStatus.label(task.status), style: textTheme.labelLarge),
                if (overdue)
                  Text(
                    'Overdue',
                    style: textTheme.labelMedium
                        ?.copyWith(color: theme.colorScheme.error),
                  )
                else if (task.isDueSoon)
                  Text(
                    'Due soon',
                    style: textTheme.labelMedium
                        ?.copyWith(color: theme.colorScheme.tertiary),
                  ),
              ],
            ),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}
