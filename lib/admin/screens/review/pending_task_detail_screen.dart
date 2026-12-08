import 'package:flutter/material.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/task.dart';
import 'reject_reason_form_screen.dart';
import '../task_detail_screen.dart';
import '../../widgets/widgets.dart';

class PendingTaskDetailScreen extends StatelessWidget {
  const PendingTaskDetailScreen({super.key, required this.task});
  final Task task;

  Future<void> _confirmComplete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Mark task as completed?'),
        content: Text(
          'This closes task ${task.id} and report ${task.reportId}. The reporter will be notified.',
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
    if (ok != true) return;
    await Repos.tasks.approveCompletion(task.id);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
        const SnackBar(content: Text('Task Approved.')
        )
    );
  }

  @override
  Widget build(BuildContext context) => TaskDetailScreen(
    task: task,
    title: 'Review task',
    bottomBar: BottomActions(
      secondary: 'Reject',
      onSecondary: () => push(context, RejectReasonFormScreen.task(task)),
      primary: 'Approve',
      onPrimary: () => _confirmComplete(context),
    ),
  );
}
