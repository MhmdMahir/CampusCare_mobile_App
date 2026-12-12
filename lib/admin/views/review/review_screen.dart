import 'package:flutter/material.dart';

import '../../view_models/review_view_model.dart';
import 'pending_reports_screen.dart';
import 'pending_tasks_screen.dart';
import '../../widgets/widgets.dart';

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
      appBar: tabAppBar(context, 'Review'),
      body: DbBuilder(
        pullToRefresh: true,
        load: const ReviewViewModel().pending,
        builder: (context, data) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text('Reports (${data.reports.length})'),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text('Tasks (${data.tasks.length})'),
                    ),
                  ],
                  selected: {_tasks},
                  onSelectionChanged: (s) => setState(() => _tasks = s.first),
                ),
              ),
            ),
            Expanded(
              child: _tasks
                  ? PendingTasksScreen(tasks: data.tasks)
                  : PendingReportsScreen(reports: data.reports),
            ),
          ],
        ),
      ),
    );
  }
}
