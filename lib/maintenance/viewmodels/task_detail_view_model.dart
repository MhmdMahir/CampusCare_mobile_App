import 'dart:async';

import 'package:url_launcher/url_launcher.dart';

import '../models/maintenance_task.dart';
import '../models/task_detail.dart';
import '../services/task_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class TaskDetailViewModel extends BaseViewModel {
  TaskDetailViewModel({
    required this.taskId,
    required this.userId,
    required TaskService taskService,
  }) : _taskService = taskService;

  final String taskId;
  final String userId;
  final TaskService _taskService;
  StreamSubscription<TaskDetail>? _subscription;

  TaskDetail? _detail;
  String? _error;
  bool _isClaiming = false;

  TaskDetail? get detail => _detail;
  String? get error => _error;
  bool get isClaiming => _isClaiming;
  TaskAction? get action => _detail?.actionFor(userId);

  bool get canGetDirections {
    final task = _detail?.task;
    return task != null &&
        task.latitude != null &&
        task.longitude != null &&
        task.status != TaskStatus.completed;
  }

  void start() {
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

  void retry() => start();

  Future<ClaimOutcome> claim() async {
    _isClaiming = true;
    notifyListeners();
    try {
      return await _taskService.claimTask(taskId: taskId, userId: userId);
    } finally {
      _isClaiming = false;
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
    _subscription?.cancel();
    super.dispose();
  }
}
