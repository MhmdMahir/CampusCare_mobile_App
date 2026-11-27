import 'package:flutter/material.dart';

import '../../../shared/repositories/repositories.dart';

import '../../../shared/models/task.dart';
import '../task_detail_screen.dart';
import '../../../shared/widgets/widgets.dart';

class AllTasksScreen extends StatelessWidget {
  const AllTasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All tasks')),
      body: DbBuilder(
        pullToRefresh: true,
        load: () => Repos.tasks.getAll(),
        builder: (context, tasks) => FilteredList<Task>(
          hint: 'Search tasks',
          scrollChips: true,
          filters: ['All', for (final s in TaskStatus.values) s.label],
          items: tasks,
          matches: (t, filter, q) =>
              (filter == 'All' || t.status.label == filter) &&
              '${t.heading} ${t.assigneeLabel}'.toLowerCase().contains(q),
          itemBuilder: (context, t) => StatusTile(
            title: t.heading,
            subtitle: '${t.assigneeLabel} · due ${shortDate(t.dueDate)}',
            status: t.status.label,
            onTap: () => push(context, TaskDetailScreen(task: t)),
          ),
        ),
      ),
    );
  }
}
