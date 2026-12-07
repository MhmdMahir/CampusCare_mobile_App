import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../models/maintenance_task.dart';
import '../services/task_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.userId,
    required this.userName,
    required this.taskService,
    this.onViewAll,
    this.onTaskTap,
  });

  final String userId;
  final String userName;
  final TaskService taskService;
  final VoidCallback? onViewAll;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Stream<List<MaintenanceTask>> _tasksStream;

  @override
  void initState() {
    super.initState();
    _tasksStream = widget.taskService.watchDashboardTasks(widget.userId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: StreamBuilder<List<MaintenanceTask>>(
          stream: _tasksStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _MessageView(
                icon: Icons.cloud_off,
                message: 'Could not load your tasks.\n${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final tasks = snapshot.data!;
            final summary = DashboardSummary.from(
              available:
                  tasks.where((t) => t.isAvailable).toList(),
              mine: tasks.where((t) => t.assignedTo == widget.userId).toList(),
            );
            return _DashboardContent(
              userName: widget.userName,
              summary: summary,
              onViewAll: widget.onViewAll,
              onTaskTap: widget.onTaskTap,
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
    this.onViewAll,
    this.onTaskTap,
  });

  final String userName;
  final DashboardSummary summary;
  final VoidCallback? onViewAll;
  final void Function(MaintenanceTask task)? onTaskTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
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

class _MessageView extends StatelessWidget {
  const _MessageView({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
