import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/completion_form.dart';
import '../models/maintenance_task.dart';
import '../services/draft_store.dart';
import '../services/task_service.dart';
import '../view_models/submit_completion_view_model.dart';

enum _LeaveChoice { keepEditing, saveAndLeave, discard }

class SubmitCompletionPage extends StatefulWidget {
  const SubmitCompletionPage({
    super.key,
    required this.task,
    required this.userId,
    required this.taskService,
    required this.draftStore,
  });

  final MaintenanceTask task;
  final String userId;
  final TaskService taskService;
  final DraftStore draftStore;

  @override
  State<SubmitCompletionPage> createState() => _SubmitCompletionPageState();
}

class _SubmitCompletionPageState extends State<SubmitCompletionPage> {
  late final SubmitCompletionViewModel _vm;
  final _detailsController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _vm = SubmitCompletionViewModel(
      task: widget.task,
      userId: widget.userId,
      taskService: widget.taskService,
      draftStore: widget.draftStore,
    );
    _restoreDraft();
  }

  @override
  void dispose() {
    _detailsController.dispose();
    _vm.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _restoreDraft() async {
    final restored = await _vm.restoreDraft();
    if (!restored || !mounted) return;
    if (_detailsController.text.isEmpty) {
      _detailsController.text = _vm.details;
    }
    _showMessage('Your saved draft has been restored.');
  }

  Future<void> _saveDraft() async {
    try {
      await _vm.saveDraft();
      if (mounted) _showMessage('Draft has been saved on this device.');
    } catch (_) {
      if (mounted) _showMessage('Could not save the draft on this device.');
    }
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take photo'),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    final problem = await _vm.addPhoto(source);
    if (problem != null && mounted) _showMessage(problem);
  }

  Future<void> _confirmRemovePhoto(int index) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove this photo?'),
        content: const Text('It will be taken out of this submission.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (remove == true) _vm.removePhoto(index);
  }

  Future<void> _confirmSubmit() async {
    FocusScope.of(context).unfocus();
    if (!_vm.validate()) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Submit this form?'),
        content: const Text(
          'The admin will check your work. You can\'t make any changes '
          'unless the task has been reopened.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Submit'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _vm.submit();
  }

  Future<void> _handleBack() async {
    final navigator = Navigator.of(context);
    switch (_vm.phase) {
      case SubmitPhase.submitting:
        return;
      case SubmitPhase.done:
        navigator.pop(true);
        return;
      case SubmitPhase.failed:
        navigator.pop();
        return;
      case SubmitPhase.editing:
        break;
    }
    if (!_vm.hasUnsavedChanges) {
      navigator.pop();
      return;
    }

    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Leave without submitting?'),
        content: const Text('You have changes that are not saved yet.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.discard),
            child: const Text('Discard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.keepEditing),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _LeaveChoice.saveAndLeave),
            child: const Text('Save draft'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null || choice == _LeaveChoice.keepEditing) {
      return;
    }
    if (choice == _LeaveChoice.saveAndLeave) {
      try {
        await _vm.saveDraft();
      } catch (_) {}
    }
    if (mounted) navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_handleBack());
      },
      child: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          switch (_vm.phase) {
            case SubmitPhase.editing:
              return _buildForm(context);
            case SubmitPhase.submitting:
              return _StatusScreen(
                title: 'Submitting',
                heading: _vm.usesOutbox
                    ? 'Saving your work...'
                    : 'Uploading your work...',
                message: _vm.usesOutbox || _vm.uploadingIndex == 0
                    ? 'Keep the app open.'
                    : 'Photo ${_vm.uploadingIndex} of ${_vm.photos.length}. '
                        'Keep the app open.',
              );
            case SubmitPhase.done:
              return _StatusScreen(
                title: 'Done',
                icon: _vm.savedForLater
                    ? Icons.cloud_upload_outlined
                    : Icons.check,
                heading: _vm.savedForLater
                    ? 'Saved on this device'
                    : 'Sending for review',
                message: _vm.savedForLater
                    ? 'You\'re repositories. Your work will be sent to the admin '
                        'automatically when you\'re back online. The task '
                        'shows "Waiting to sync" until then.'
                    : 'Your work is being sent to the admin. You\'ll get a '
                        'notification when it\'s approved or reopened.',
                primaryLabel: 'Back to my tasks',
                onPrimary: () => Navigator.pop(context, true),
              );
            case SubmitPhase.failed:
              return _StatusScreen(
                title: 'Something went wrong',
                icon: Icons.close,
                heading: 'Couldn\'t submit',
                message: '${_vm.errorMessage ?? ''}\n\n'
                    'Your work is saved as a draft on this device.',
                secondaryLabel: 'Cancel',
                onSecondary: () => Navigator.pop(context),
                primaryLabel: 'Try again',
                onPrimary: _vm.submit,
              );
          }
        },
      ),
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final task = widget.task;
    final photos = _vm.photos;
    final photoError = _vm.photoError;
    final subtitle = [task.venueName, task.categoryName]
        .where((part) => part.isNotEmpty)
        .join(' · ');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit completion'),
        leading: BackButton(onPressed: _handleBack),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${task.shortId} - ${task.title}',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Completion photos', style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < photos.length; i++)
                _PhotoThumb(
                  bytes: photos[i].bytes,
                  onRemove: () => _confirmRemovePhoto(i),
                ),
              if (_vm.canAddPhoto)
                _AddPhotoTile(onTap: _addPhoto, hasError: photoError != null),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            photoError ??
                '${photos.length} of ${CompletionForm.maxPhotos} photos',
            style: theme.textTheme.bodySmall?.copyWith(
              color: photoError != null ? theme.colorScheme.error : null,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _detailsController,
            minLines: 4,
            maxLines: 8,
            maxLength: CompletionForm.maxDetailsLength,
            textCapitalization: TextCapitalization.sentences,
            onChanged: _vm.setDetails,
            decoration: InputDecoration(
              labelText: 'Work done',
              hintText: 'Describe what you fixed and how.',
              helperText:
                  'At least ${CompletionForm.minDetailsLength} characters. '
                  'The admin will review this.',
              errorText: _vm.detailsError,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: OutlinedButton(
                    onPressed: _saveDraft,
                    child: const Text('Save draft'),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    onPressed: _confirmSubmit,
                    child: const Text('Submit completion'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 88,
      height: 88,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.memory(bytes, fit: BoxFit.cover),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: Material(
              color: Colors.black54,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(Icons.close, size: 16, color: Colors.white),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onTap, required this.hasError});

  final VoidCallback onTap;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = hasError ? scheme.error : scheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 88,
        height: 88,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 1.5),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.photo_camera_outlined, color: color),
            const SizedBox(height: 4),
            Text('Add', style: TextStyle(color: color)),
          ],
        ),
      ),
    );
  }
}

class _StatusScreen extends StatelessWidget {
  const _StatusScreen({
    required this.title,
    required this.heading,
    required this.message,
    this.icon,
    this.primaryLabel,
    this.onPrimary,
    this.secondaryLabel,
    this.onSecondary,
  });

  final String title;
  final String heading;
  final String message;
  final IconData? icon;
  final String? primaryLabel;
  final VoidCallback? onPrimary;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(title), automaticallyImplyLeading: false),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: icon == null
                    ? const CircularProgressIndicator()
                    : Icon(icon, size: 36),
              ),
              const SizedBox(height: 16),
              Text(
                heading,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: primaryLabel == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Row(
                  children: [
                    if (secondaryLabel != null) ...[
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            onPressed: onSecondary,
                            child: Text(secondaryLabel!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: FilledButton(
                          onPressed: onPrimary,
                          child: Text(primaryLabel!),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
