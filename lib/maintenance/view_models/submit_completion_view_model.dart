import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../models/completion_draft.dart';
import '../models/completion_form.dart';
import '../models/maintenance_task.dart';
import '../repositories/maintenance_offline.dart';
import '../services/draft_store.dart';
import '../services/task_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

enum SubmitPhase { editing, submitting, done, failed }

class PickedPhoto {
  PickedPhoto({required this.file, required this.bytes});

  final XFile file;
  final Uint8List bytes;
  String? uploadedPath;
}

class SubmitCompletionViewModel extends BaseViewModel {
  SubmitCompletionViewModel({
    required this.task,
    required this.userId,
    required TaskService taskService,
    required DraftStore draftStore,
    MaintenanceOffline? offline,
    ImagePicker? picker,
  })  : _taskService = taskService,
        _draftStore = draftStore,
        _offline = offline ?? MaintenanceOffline.current,
        _picker = picker ?? ImagePicker();

  final MaintenanceTask task;
  final String userId;
  final TaskService _taskService;
  final DraftStore _draftStore;
  final MaintenanceOffline? _offline;
  final ImagePicker _picker;

  final List<PickedPhoto> _photos = [];
  String _details = '';
  SubmitPhase _phase = SubmitPhase.editing;
  bool _showErrors = false;
  bool _dirty = false;
  int _uploadingIndex = 0;
  String? _errorMessage;
  bool _savedForLater = false;

  List<PickedPhoto> get photos => List.unmodifiable(_photos);
  String get details => _details;
  SubmitPhase get phase => _phase;
  int get uploadingIndex => _uploadingIndex;
  String? get errorMessage => _errorMessage;
  bool get savedForLater => _savedForLater;
  bool get usesOutbox => _offline != null;
  bool get canAddPhoto => _photos.length < CompletionForm.maxPhotos;

  String? get photoError =>
      _showErrors ? CompletionForm.validatePhotos(_photos.length) : null;

  String? get detailsError =>
      _showErrors ? CompletionForm.validateDetails(_details) : null;

  bool get hasUnsavedChanges =>
      _dirty && (_details.trim().isNotEmpty || _photos.isNotEmpty);

  Future<bool> restoreDraft() async {
    final CompletionDraft? draft;
    try {
      draft = await _draftStore.load(task.id);
    } catch (error) {
      logError('LoadDraft', error);
      return false;
    }
    if (draft == null) return false;

    final restored = <PickedPhoto>[];
    for (final path in draft.photoPaths) {
      try {
        final file = XFile(path);
        restored.add(PickedPhoto(file: file, bytes: await file.readAsBytes()));
      } catch (_) {}
    }
    if (_details.isEmpty) _details = draft.details;
    if (_photos.isEmpty) _photos.addAll(restored);
    _dirty = false;
    notifyListeners();
    return true;
  }

  void setDetails(String value) {
    _details = value;
    _dirty = true;
    if (_showErrors) notifyListeners();
  }

  Future<String?> addPhoto(ImageSource source) async {
    if (!canAddPhoto) {
      return 'You can add up to ${CompletionForm.maxPhotos} photos.';
    }
    try {
      final file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null) return null;
      final bytes = await file.readAsBytes();
      final sizeError = CompletionForm.validatePhotoSize(bytes.length);
      if (sizeError != null) return sizeError;
      _photos.add(PickedPhoto(file: file, bytes: bytes));
      _dirty = true;
      notifyListeners();
      return null;
    } catch (error) {
      logError('AddPhoto', error);
      return 'Could not add the photo. Check that the app is allowed to '
          'use the camera and photos.';
    }
  }

  void removePhoto(int index) {
    _photos.removeAt(index);
    _dirty = true;
    notifyListeners();
  }

  Future<void> saveDraft() async {
    await _draftStore.save(
      task.id,
      CompletionDraft(
        details: _details,
        photoPaths: _photos.map((p) => p.file.path).toList(),
      ),
    );
    _dirty = false;
  }

  bool validate() {
    _showErrors = true;
    notifyListeners();
    return CompletionForm.validatePhotos(_photos.length) == null &&
        CompletionForm.validateDetails(_details) == null;
  }

  Future<void> submit() async {
    final offline = _offline;
    if (offline != null) return _queue(offline);

    _phase = SubmitPhase.submitting;
    _uploadingIndex = 0;
    _errorMessage = null;
    notifyListeners();

    try {
      for (var i = 0; i < _photos.length; i++) {
        _uploadingIndex = i + 1;
        notifyListeners();
        final photo = _photos[i];
        photo.uploadedPath ??= await _taskService.uploadCompletionPhoto(
          taskId: task.id,
          bytes: photo.bytes,
          fileName: photo.file.name,
          contentType: photo.file.mimeType,
        );
      }

      await _taskService.submitCompletion(
        taskId: task.id,
        userId: userId,
        details: _details.trim(),
        photoPaths: _photos.map((p) => p.uploadedPath!).toList(),
      );
      await _draftStore.clear(task.id);
      _dirty = false;
      _phase = SubmitPhase.done;
    } catch (error) {
      logError('Submit', error);
      try {
        await saveDraft();
      } catch (draftError) {
        logError('SaveDraft', draftError);
      }
      _errorMessage = friendlyError(error);
      _phase = SubmitPhase.failed;
    }
    notifyListeners();
  }

  Future<void> _queue(MaintenanceOffline offline) async {
    _phase = SubmitPhase.submitting;
    _errorMessage = null;
    notifyListeners();
    try {
      await offline.queueSubmission(
        task: task,
        details: _details.trim(),
        photos: [
          for (final photo in _photos)
            PendingPhoto(
              bytes: photo.bytes,
              name: photo.file.name,
              mimeType: photo.file.mimeType,
            ),
        ],
      );
      try {
        await _draftStore.clear(task.id);
      } catch (error) {
        logError('ClearDraft', error);
      }
      _dirty = false;
      _savedForLater = !offline.online;
      _phase = SubmitPhase.done;
    } catch (error) {
      logError('QueueSubmission', error);
      try {
        await saveDraft();
      } catch (draftError) {
        logError('SaveDraft', draftError);
      }
      _errorMessage = friendlyError(error);
      _phase = SubmitPhase.failed;
    }
    notifyListeners();
  }
}
