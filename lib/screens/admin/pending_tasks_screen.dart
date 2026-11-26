import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'pending_task_detail_screen.dart';
import 'widgets.dart';

/// List of tasks waiting for review. Shown inside the Review tab.
class PendingTasksScreen extends StatelessWidget {
  const PendingTasksScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      for (final (title, subtitle) in pendingTasks)
        StatusTile(
          title: title,
          subtitle: subtitle,
          status: 'Pending review',
          onTap: () => push(context, const PendingTaskDetailScreen()),
        ),
    ],
  );
}
