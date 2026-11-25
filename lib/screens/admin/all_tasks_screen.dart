import 'package:flutter/material.dart';

import 'task_detail_screen.dart';
import 'widgets.dart';

class AllTasksScreen extends StatelessWidget {
  const AllTasksScreen({super.key});

  // Sample data from the Figma design. Replace with real data later.
  static const _tasks = [
    ('T-0087 · Replace fan motor', 'Ahmad · due 20 Nov', 'In progress'),
    ('T-0086 · Fix pipe leak', 'Kumar · due 19 Nov', 'Pending review'),
    ('T-0085 · Repair chair', 'Siti · due 18 Nov', 'Completed'),
    ('T-0084 · Reset router', 'Ahmad · due 18 Nov', 'Assigned'),
    ('T-0083 · Clean aircon filter', 'Kumar · due 17 Nov', 'Pending review'),
    ('T-0082 · Replace light tube', 'Siti · due 16 Nov', 'Completed'),
  ];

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
        items: _tasks,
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
