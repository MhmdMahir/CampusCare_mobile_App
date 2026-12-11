import 'package:flutter/material.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/task.dart';
import 'reject_reason_form_screen.dart';
import '../task_detail_screen.dart';
import '../../widgets/widgets.dart';

class PendingTaskDetailScreen extends StatefulWidget {
  const PendingTaskDetailScreen({super.key, required this.task});
  final Task task;

  @override
  State<PendingTaskDetailScreen> createState() =>
      _PendingTaskDetailScreenState();
}

class _PendingTaskDetailScreenState extends State<PendingTaskDetailScreen> {
  bool _busy = false;

  Future<void> _confirmComplete() async {
    final task = widget.task;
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
    if (ok != true || _busy || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await Repos.tasks.approveCompletion(task.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Couldn’t approve. Check your connection and try again.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Task Approved.')));
  }

  @override
  Widget build(BuildContext context) => TaskDetailScreen(
    task: widget.task,
    title: 'Review task',
    bottomBar: BottomActions(
      onlineOnly: true,
      secondary: 'Reject',
      onSecondary: _busy
          ? null
          : () => push(context, RejectReasonFormScreen.task(widget.task)),
      primary: 'Approve',
      onPrimary: _busy ? null : _confirmComplete,
    ),
  );
}
