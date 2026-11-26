import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'task_detail_screen.dart';
import 'widgets.dart';

class AllTasksScreen extends StatelessWidget {
  const AllTasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All tasks')),
      body: FilteredList(
        hint: 'Search tasks',
        filters: const [
          'All',
          'Assigned',
          'In progress',
          'Pending review',
          'Completed',
        ],
        items: allTasks,
        matches: (t, filter, q) =>
            (filter == 'All' || t.$3 == filter) &&
            '${t.$1} ${t.$2}'.toLowerCase().contains(q),
        itemBuilder: (context, t) => StatusTile(
          title: t.$1,
          subtitle: t.$2,
          status: t.$3,
          onTap: () => push(context, const TaskDetailScreen()),
        ),
      ),
    );
  }
}
