import 'package:flutter/material.dart';

import 'pending_task_detail_screen.dart';
import 'widgets.dart';

/// List of tasks waiting for review. Shown inside the Review tab.
class PendingTasksScreen extends StatelessWidget {
  const PendingTasksScreen({super.key});

  // Sample data from the Figma design. Replace with real data later.
  static const tasks = [
    ('T-0086 · Fix pipe leak', 'Kumar · due 19 Nov'),
    ('T-0083 · Clean aircon filter', 'Kumar · due 17 Nov'),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      for (final (title, subtitle) in tasks)
        StatusTile(
          title: title,
          subtitle: subtitle,
          status: 'Pending review',
          onTap: () => push(context, const PendingTaskDetailScreen()),
        ),
    ],
  );
}
