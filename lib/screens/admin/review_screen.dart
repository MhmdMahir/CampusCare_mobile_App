import 'package:flutter/material.dart';

import 'pending_reports_screen.dart';
import 'pending_tasks_screen.dart';

/// Review tab: segmented switch between pending reports and tasks awaiting review.
class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  bool _tasks = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          const SliverAppBar(pinned: true, title: Text('Review')),
        ],
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(
                        'Reports (${PendingReportsScreen.reports.length})',
                      ),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Tasks (${PendingTasksScreen.tasks.length})'),
                    ),
                  ],
                  selected: {_tasks},
                  onSelectionChanged: (s) => setState(() => _tasks = s.first),
                ),
              ),
            ),
            Expanded(
              child: _tasks
                  ? const PendingTasksScreen()
                  : const PendingReportsScreen(),
            ),
          ],
        ),
      ),
    );
  }
}
