import 'package:flutter/material.dart';

import '../models/maintenance_task.dart';
import '../models/task_detail.dart';
import '../models/task_submission.dart';
import '../services/task_service.dart';
import '../utils/date_format.dart';
import '../utils/errors.dart';
import '../view_models/task_detail_view_model.dart';
import '../widgets/info_row.dart';
import '../widgets/message_view.dart';

class TaskDetailPage extends StatefulWidget {
  const TaskDetailPage({
    super.key,
    required this.taskId,
    required this.userId,
    required this.taskService,
    this.onSubmitCompletion,
  });

  final String taskId;
  final String userId;
  final TaskService taskService;
  final void Function(MaintenanceTask task)? onSubmitCompletion;

  @override
  State<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  late final TaskDetailViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = TaskDetailViewModel(
      taskId: widget.taskId,
      userId: widget.userId,
      taskService: widget.taskService,
    )..start();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _retrySubmission() async {
    try {
      await _vm.retrySubmission();
      if (mounted) _showMessage('Trying to send your submission again.');
    } catch (error) {
      if (mounted) _showMessage(friendlyError(error));
    }
  }

  Future<void> _confirmDiscard() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard this submission?'),
        content: const Text(
          'The photos and text you submitted will be deleted from this '
          'device. You can submit the task again afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard != true || !mounted) return;
    try {
      await _vm.discardSubmission();
      if (mounted) _showMessage('Submission discarded.');
    } catch (error) {
      if (mounted) _showMessage(friendlyError(error));
    }
  }

  Future<void> _confirmClaim(MaintenanceTask task) async {
    if (!_vm.online) {
      _showMessage(
        'You\'re repositories. Connect to the internet to claim this task.',
      );
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Claim this task?'),
        content: Text(
          '${task.shortId} will move to My tasks and other maintenance '
          'staff won\'t see it anymore.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Claim'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ClaimOutcome outcome;
    try {
      outcome = await _vm.claim();
    } catch (error) {
      if (mounted) _showMessage(friendlyError(error));
      return;
    }
    if (!mounted) return;

    if (outcome == ClaimOutcome.claimed) {
      Navigator.pop(context, ClaimOutcome.claimed);
      return;
    }
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Already claimed'),
        content: const Text(
          'Someone else claimed this task a moment ago. '
          'It has been removed from Available.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to tasks'),
          ),
        ],
      ),
    );
    if (mounted) Navigator.pop(context, ClaimOutcome.taken);
  }

  Future<void> _openDirections() async {
    final opened = await _vm.openDirections();
    if (!opened && mounted) {
      _showMessage('Could not open maps. Check that a maps app is installed.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final detail = _vm.detail;
        final Widget body;
        if (detail == null && _vm.error != null) {
          body = MessageView(
            icon: Icons.cloud_off,
            title: 'Could not load this task',
            message: _vm.error!,
            actionLabel: 'Try again',
            onAction: _vm.retry,
          );
        } else if (detail == null) {
          body = const Center(child: CircularProgressIndicator());
        } else {
          body = _buildBody(context, detail);
        }
        return Scaffold(
          appBar: AppBar(title: const Text('Task detail')),
          body: body,
          bottomNavigationBar:
              detail == null ? null : _buildActionBar(context, detail),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, TaskDetail detail) {
    final task = detail.task;
    final submission = detail.latestSubmission;
    final theme = Theme.of(context);
    final action = detail.actionFor(widget.userId);
    final canNavigate = _vm.canGetDirections;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (!_vm.online)
          const _Banner(
            message: 'You\'re repositories. Showing details saved on this device.',
          ),
        if (action == TaskAction.waitingToSync)
          const _Banner(
            title: 'Waiting to sync',
            message: 'Your submission is saved on this device and will be '
                'sent automatically when you\'re back online.',
          ),
        if (action == TaskAction.notSent)
          _Banner(
            title: 'Your submission wasn\'t sent',
            message: task.syncError ?? 'Something went wrong. Try again.',
          ),
        if (task.status == TaskStatus.rework)
          _Banner(
            title: 'Reopened by admin',
            message: detail.rejectionReason == null
                ? 'The admin asked you to redo this task.'
                : '"${detail.rejectionReason}"',
          ),
        if (action == TaskAction.pendingReview)
          const _Banner(
            message: 'Waiting for admin to review. You\'ll be notified '
                'when it\'s approved or reopened.',
          ),
        if (action == TaskAction.unavailable)
          const _Banner(message: 'This task has been claimed by another worker.'),
        Text(
          '${task.shortId} - ${task.title}',
          style: theme.textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        InfoRow(
          label: 'Status',
          value: task.isOverdue && task.status != TaskStatus.overdue
              ? '${TaskStatus.label(task.status)} · Overdue'
              : TaskStatus.label(task.status),
          valueColor: task.isOverdue ? theme.colorScheme.error : null,
        ),
        InfoRow(label: 'Venue', value: task.venueName),
        if (task.categoryName.isNotEmpty)
          InfoRow(label: 'Category', value: task.categoryName),
        InfoRow(label: 'Priority', value: task.priorityLabel),
        if (task.dueAt != null)
          InfoRow(label: 'Due date', value: formatDate(task.dueAt!)),
        if (submission?.submittedAt != null &&
            task.status != TaskStatus.open &&
            _vm.pendingDetails == null)
          InfoRow(
            label: 'Submitted',
            value: formatDateTime(submission!.submittedAt!),
          ),
        if (task.completedAt != null)
          InfoRow(
            label: 'Completed',
            value: formatDateTime(task.completedAt!),
          ),
        if (canNavigate) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _openDirections,
            icon: const Icon(Icons.directions),
            label: const Text('Get directions'),
          ),
        ],
        const SizedBox(height: 16),
        _PhotoBox(
          url: detail.reportPhotoUrl,
          placeholder: task.photoUrl != null && !_vm.online
              ? 'Photo shows when you\'re online'
              : 'No report photo',
        ),
        _Section(
          title: 'Description',
          body: task.description.isEmpty ? 'No description.' : task.description,
        ),
        if (task.instructions.isNotEmpty)
          _Section(title: 'Instructions from admin', body: task.instructions),
        if (_vm.pendingDetails != null)
          _Section(
            title: 'Your submission (not sent yet)',
            body: _vm.pendingDetails!,
          ),
        if (submission != null &&
            action != TaskAction.claim &&
            _vm.pendingDetails == null)
          _SubmissionSection(
            task: task,
            submission: submission,
            photoUrls: detail.submissionPhotoUrls,
          ),
      ],
    );
  }

  Widget _buildActionBar(BuildContext context, TaskDetail detail) {
    final action = detail.actionFor(widget.userId);
    final Widget button;
    switch (action) {
      case TaskAction.claim:
        button = FilledButton(
          onPressed: _vm.isClaiming ? null : () => _confirmClaim(detail.task),
          child: _vm.isClaiming
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Claim task'),
        );
      case TaskAction.submit:
        button = FilledButton(
          onPressed: widget.onSubmitCompletion == null
              ? null
              : () => widget.onSubmitCompletion!(detail.task),
          child: const Text('Submit completion'),
        );
      case TaskAction.pendingReview:
        button = const FilledButton(onPressed: null, child: Text('Pending review'));
      case TaskAction.waitingToSync:
        button = const FilledButton(
          onPressed: null,
          child: Text('Waiting to sync'),
        );
      case TaskAction.notSent:
        button = Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _vm.isUpdatingSync ? null : _confirmDiscard,
                child: const Text('Discard'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton(
                onPressed: _vm.isUpdatingSync ? null : _retrySubmission,
                child: const Text('Retry sending'),
              ),
            ),
          ],
        );
      case TaskAction.closed:
        button = const FilledButton(onPressed: null, child: Text('Task closed'));
      case TaskAction.unavailable:
        button = const FilledButton(onPressed: null, child: Text('Not available'));
    }
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: SizedBox(height: 48, child: button),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.message, this.title});

  final String message;
  final String? title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Text(
              title!,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          Text(message, style: theme.textTheme.bodyMedium),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _SubmissionSection extends StatelessWidget {
  const _SubmissionSection({
    required this.task,
    required this.submission,
    required this.photoUrls,
  });

  final MaintenanceTask task;
  final TaskSubmission submission;
  final List<String> photoUrls;

  @override
  Widget build(BuildContext context) {
    final title = switch (task.status) {
      TaskStatus.completed => 'Completion proof',
      TaskStatus.pendingReview => 'Your submission',
      _ => 'Your last submission',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Section(title: title, body: submission.details),
        for (final url in photoUrls)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _PhotoBox(url: url, placeholder: 'Photo unavailable'),
          ),
      ],
    );
  }
}

class _PhotoBox extends StatelessWidget {
  const _PhotoBox({required this.url, required this.placeholder});

  final String? url;
  final String placeholder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallback = Container(
      color: theme.colorScheme.surfaceContainerHigh,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.image_outlined, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(placeholder, style: theme.textTheme.bodySmall),
        ],
      ),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: url == null || url!.isEmpty
            ? fallback
            : Image.network(
                url!,
                fit: BoxFit.cover,
                cacheWidth: 1200,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(child: CircularProgressIndicator()),
                errorBuilder: (context, error, stack) => fallback,
              ),
      ),
    );
  }
}
