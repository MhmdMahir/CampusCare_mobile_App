import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../models/maintenance_task.dart';
import '../models/task_detail.dart';
import '../repositories/maintenance_offline.dart';
import '../services/task_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class TaskDetailViewModel extends BaseViewModel {
  TaskDetailViewModel({
    required this.taskId,
    required this.userId,
    required TaskService taskService,
    MaintenanceOffline? offline,
  })  : _taskService = taskService,
        _offline = offline ?? MaintenanceOffline.current;

  final String taskId;
  final String userId;
  final TaskService _taskService;
  final MaintenanceOffline? _offline;
  StreamSubscription<TaskDetail>? _subscription;
  final Map<String, String> _photoLinks = {};
  int _request = 0;

  TaskDetail? _detail;
  String? _pendingDetails;
  String? _error;
  bool _isClaiming = false;
  bool _isUpdatingSync = false;

  TaskDetail? get detail => _detail;
  String? get pendingDetails => _pendingDetails;
  String? get error => _error;
  bool get isClaiming => _isClaiming;
  bool get isUpdatingSync => _isUpdatingSync;
  bool get online => _offline?.online ?? true;
  TaskAction? get action => _detail?.actionFor(userId);

  bool get canGetDirections {
    final task = _detail?.task;
    return task != null &&
        task.latitude != null &&
        task.longitude != null &&
        task.status != TaskStatus.completed;
  }

  void start() {
    final offline = _offline;
    if (offline == null) {
      _startLive();
      return;
    }
    offline.status.addListener(_loadCached);
    unawaited(_loadCached());
  }

  void _startLive() {
    _subscription?.cancel();
    _error = null;
    notifyListeners();
    _subscription = _taskService.watchTaskDetail(taskId).listen(
      (detail) {
        _detail = detail;
        _error = null;
        notifyListeners();
      },
      onError: (Object error) {
        logError('TaskDetail', error);
        _error = friendlyError(error);
        notifyListeners();
      },
    );
  }

  Future<void> _loadCached() async {
    final offline = _offline!;
    final request = ++_request;
    try {
      final cached = await offline.cachedTask(taskId);
      if (isDisposed || request != _request) return;
      if (cached == null) {
        if (!offline.online) {
          _error = 'This task isn\'t saved on this device yet. '
              'Connect to the internet to load it.';
        } else {
          final live = await _taskService.fetchTaskDetail(taskId);
          if (isDisposed || request != _request) return;
          _detail = live;
          _pendingDetails = null;
          _error = null;
        }
        notifyListeners();
        return;
      }

      final reportPhoto = await _link(
        cached.task.photoUrl,
        TaskService.reportBucket,
      );
      final submissionPhotos = <String>[];
      for (final path in cached.latestSubmission?.photoUrls ?? const []) {
        final link = await _link(path, TaskService.completionBucket);
        if (link != null) submissionPhotos.add(link);
      }
      if (isDisposed || request != _request) return;
      _detail = TaskDetail(
        task: cached.task,
        latestSubmission: cached.latestSubmission,
        reportPhotoUrl: reportPhoto,
        submissionPhotoUrls: submissionPhotos,
      );
      _pendingDetails = cached.pendingDetails;
      _error = null;
    } catch (error) {
      if (isDisposed || request != _request) return;
      logError('TaskDetailCache', error);
      _error = friendlyError(error);
    }
    notifyListeners();
  }

  Future<String?> _link(String? value, String bucket) async {
    if (value == null || value.isEmpty) return null;
    final saved = _photoLinks[value];
    if (saved != null) return saved;
    if (!online) return null;
    final link = await _taskService.resolvePhotoUrl(value, bucket: bucket);
    if (link != null) _photoLinks[value] = link;
    return link;
  }

  void retry() {
    final offline = _offline;
    if (offline == null) {
      _startLive();
    } else {
      offline.requestSync();
      unawaited(_loadCached());
    }
  }

  Future<ClaimOutcome> claim() async {
    final offline = _offline;
    if (offline != null && !offline.online) {
      throw const AppException(
        'You\'re repositories. Connect to the internet to claim this task, '
        'so it isn\'t given to two workers.',
      );
    }
    _isClaiming = true;
    notifyListeners();
    try {
      final outcome = await _taskService.claimTask(
        taskId: taskId,
        userId: userId,
      );
      if (outcome == ClaimOutcome.claimed) await offline?.markClaimed(taskId);
      return outcome;
    } finally {
      _isClaiming = false;
      notifyListeners();
    }
  }

  Future<void> retrySubmission() => _updateSync(
        (offline) => offline.retrySubmission(taskId),
      );

  Future<void> discardSubmission() => _updateSync(
        (offline) => offline.discardSubmission(taskId),
      );

  Future<void> _updateSync(
    Future<void> Function(MaintenanceOffline offline) action,
  ) async {
    final offline = _offline;
    if (offline == null) return;
    _isUpdatingSync = true;
    notifyListeners();
    try {
      await action(offline);
    } finally {
      _isUpdatingSync = false;
      notifyListeners();
    }
  }

  Future<bool> openDirections() async {
    final task = _detail?.task;
    if (task == null || task.latitude == null || task.longitude == null) {
      return false;
    }
    final uri = Uri.parse(
      'https://www.google.com/maps/search/?api=1'
      '&query=${task.latitude},${task.longitude}',
    );
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (error) {
      logError('Directions', error);
      return false;
    }
  }

  @override
  void dispose() {
    _offline?.status.removeListener(_loadCached);
    _subscription?.cancel();
    super.dispose();
  }
}
