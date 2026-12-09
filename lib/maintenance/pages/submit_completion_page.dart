import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/completion_draft.dart';
import '../models/maintenance_task.dart';
import '../services/draft_store.dart';
import '../services/task_service.dart';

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

enum _Phase { editing, submitting, done, failed }

class _PickedPhoto {
  _PickedPhoto({required this.file, required this.bytes});

  final XFile file;
  final Uint8List bytes;
  String? uploadedPath;
}

class _SubmitCompletionPageState extends State<SubmitCompletionPage> {
  static const _maxPhotos = 3;

  final _detailsController = TextEditingController();
  final _picker = ImagePicker();
  final List<_PickedPhoto> _photos = [];

  _Phase _phase = _Phase.editing;
  bool _showErrors = false;
  int _uploadingIndex = 0;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _restoreDraft();
  }

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  bool get _hasPhotoError => _showErrors && _photos.isEmpty;

  bool get _hasDetailsError =>
      _showErrors && _detailsController.text.trim().isEmpty;

  Future<void> _restoreDraft() async {
    final draft = await widget.draftStore.load(widget.task.id);
    if (draft == null) return;

    final restored = <_PickedPhoto>[];
    for (final path in draft.photoPaths) {
      try {
        final file = XFile(path);
        restored.add(_PickedPhoto(file: file, bytes: await file.readAsBytes()));
      } catch (_) {}
    }
    if (!mounted) return;

    setState(() {
      if (_detailsController.text.isEmpty) {
        _detailsController.text = draft.details;
      }
      if (_photos.isEmpty) _photos.addAll(restored);
    });
    _showMessage('Your saved draft has been restored.');
  }

  Future<void> _saveDraft({bool quiet = false}) async {
    await widget.draftStore.save(
      widget.task.id,
      CompletionDraft(
        details: _detailsController.text,
        photoPaths: _photos.map((p) => p.file.path).toList(),
      ),
    );
    if (!quiet && mounted) _showMessage('Draft has been saved on this device.');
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

    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      setState(() => _photos.add(_PickedPhoto(file: file, bytes: bytes)));
    } catch (error) {
      if (mounted) _showMessage('Could not add photo. $error');
    }
  }

  void _removePhoto(int index) => setState(() => _photos.removeAt(index));

  Future<void> _confirmSubmit() async {
    FocusScope.of(context).unfocus();
    if (_photos.isEmpty || _detailsController.text.trim().isEmpty) {
      setState(() => _showErrors = true);
      return;
    }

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
    if (confirmed == true) await _submit();
  }

  Future<void> _submit() async {
    setState(() {
      _phase = _Phase.submitting;
      _uploadingIndex = 0;
      _errorMessage = null;
    });

    try {
      for (var i = 0; i < _photos.length; i++) {
        if (!mounted) return;
        setState(() => _uploadingIndex = i + 1);
        final photo = _photos[i];
        photo.uploadedPath ??= await widget.taskService.uploadCompletionPhoto(
          taskId: widget.task.id,
          bytes: photo.bytes,
          fileName: photo.file.name,
          contentType: photo.file.mimeType,
        );
      }

      await widget.taskService.submitCompletion(
        taskId: widget.task.id,
        userId: widget.userId,
        details: _detailsController.text.trim(),
        photoPaths: _photos.map((p) => p.uploadedPath!).toList(),
      );
      await widget.draftStore.clear(widget.task.id);
      if (mounted) setState(() => _phase = _Phase.done);
    } catch (error) {
      await _saveDraft(quiet: true);
      if (mounted) {
        setState(() {
          _phase = _Phase.failed;
          _errorMessage = '$error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _phase != _Phase.submitting,
      child: switch (_phase) {
        _Phase.editing => _buildForm(context),
        _Phase.submitting => _StatusScreen(
            title: 'Submitting',
            heading: 'Uploading your work...',
            message: _uploadingIndex == 0
                ? 'Keep the app open.'
                : 'Photo $_uploadingIndex of ${_photos.length}. '
                    'Keep the app open.',
          ),
        _Phase.done => _StatusScreen(
            title: 'Done',
            icon: Icons.check,
            heading: 'Sent for review',
            message: 'The admin will check your work. You\'ll get a '
                'notification when it\'s approved or reopened.',
            primaryLabel: 'Back to my tasks',
            onPrimary: () => Navigator.pop(context, true),
          ),
        _Phase.failed => _StatusScreen(
            title: 'Something went wrong',
            icon: Icons.close,
            heading: 'Couldn\'t submit',
            message: 'Your work is saved as a draft on this device. '
                'Try submitting again.\n\n${_errorMessage ?? ''}',
            secondaryLabel: 'Cancel',
            onSecondary: () => Navigator.pop(context),
            primaryLabel: 'Try again',
            onPrimary: _submit,
          ),
      },
    );
  }

  Widget _buildForm(BuildContext context) {
    final theme = Theme.of(context);
    final task = widget.task;
    final subtitle = [task.venueName, task.categoryName]
        .where((part) => part.isNotEmpty)
        .join(' · ');

    return Scaffold(
      appBar: AppBar(title: const Text('Submit completion')),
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
              for (var i = 0; i < _photos.length; i++)
                _PhotoThumb(
                  bytes: _photos[i].bytes,
                  onRemove: () => _removePhoto(i),
                ),
              if (_photos.length < _maxPhotos)
                _AddPhotoTile(onTap: _addPhoto, hasError: _hasPhotoError),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _hasPhotoError
                ? '*Add at least 1 photo'
                : 'Up to $_maxPhotos photos',
            style: theme.textTheme.bodySmall?.copyWith(
              color: _hasPhotoError ? theme.colorScheme.error : null,
            ),
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _detailsController,
            minLines: 4,
            maxLines: 8,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) {
              if (_showErrors) setState(() {});
            },
            decoration: InputDecoration(
              labelText: 'Work done',
              hintText: 'Describe what you have fixed.',
              helperText: 'The admin will review this',
              errorText: _hasDetailsError ? 'Describe the work you did' : null,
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
                    onPressed: () => _saveDraft(),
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
