import 'dart:async';

import '../models/dashboard_summary.dart';
import '../models/maintenance_task.dart';
import '../services/task_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class TaskFeedViewModel extends BaseViewModel {
  TaskFeedViewModel({required this.userId, required TaskService taskService})
      : _taskService = taskService;

  final String userId;
  final TaskService _taskService;
  StreamSubscription<List<MaintenanceTask>>? _subscription;
  Completer<void>? _refreshCompleter;

  List<MaintenanceTask> _tasks = const [];
  bool _hasLoaded = false;
  String? _error;
  DashboardSummary? _summary;

  List<MaintenanceTask> get tasks => _tasks;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;

  DashboardSummary get summary => _summary ??= DashboardSummary.from(
        available: _tasks.where((t) => t.isAvailable).toList(),
        mine: _tasks.where((t) => t.assignedTo == userId).toList(),
      );

  void start() {
    _subscription?.cancel();
    _error = null;
    notifyListeners();
    _subscription = _taskService.watchWorkerTasks(userId).listen(
      (tasks) {
        _tasks = tasks;
        _summary = null;
        _hasLoaded = true;
        _error = null;
        notifyListeners();
        _finishRefresh();
      },
      onError: (Object error) {
        logError('TaskFeed', error);
        _error = friendlyError(error);
        notifyListeners();
        _finishRefresh();
      },
    );
  }

  void retry() => start();

  Future<void> refresh() {
    _finishRefresh();
    final completer = Completer<void>();
    _refreshCompleter = completer;
    start();
    return completer.future.timeout(
      const Duration(seconds: 15),
      onTimeout: () {},
    );
  }

  void _finishRefresh() {
    final completer = _refreshCompleter;
    _refreshCompleter = null;
    if (completer != null && !completer.isCompleted) completer.complete();
  }

  @override
  void dispose() {
    _finishRefresh();
    _subscription?.cancel();
    super.dispose();
  }
}
