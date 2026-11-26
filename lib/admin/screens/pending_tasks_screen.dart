import 'package:flutter/material.dart';

import '../../shared/models/task.dart';
import 'pending_task_detail_screen.dart';
import 'widgets.dart';

/// List of tasks waiting for review. Shown inside the Review tab.
class PendingTasksScreen extends StatelessWidget {
  const PendingTasksScreen({super.key, required this.tasks});
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks waiting for review.'));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final t in tasks)
          StatusTile(
            title: t.heading,
            subtitle: '${t.assigneeLabel} · due ${shortDate(t.dueDate)}',
            status: t.status.label,
            onTap: () => push(context, PendingTaskDetailScreen(task: t)),
          ),
      ],
    );
  }
}
