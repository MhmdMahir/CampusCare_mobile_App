import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'reject_reason_form_screen.dart';
import 'task_detail_screen.dart';
import 'widgets.dart';

class PendingTaskDetailScreen extends StatelessWidget {
  const PendingTaskDetailScreen({super.key});

  Future<void> _confirmComplete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark task as completed?'),
        content: Text(
          'This closes task ${sampleTask.id} and report ${sampleTask.reportId}. The reporter will be notified.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Mark completed'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => TaskDetailScreen(
    title: 'Review task',
    status: 'Pending review',
    bottomBar: BottomActions(
      secondary: 'Reject',
      onSecondary: () => push(context, RejectReasonFormScreen.task()),
      primary: 'Approve',
      onPrimary: () => _confirmComplete(context),
    ),
  );
}
