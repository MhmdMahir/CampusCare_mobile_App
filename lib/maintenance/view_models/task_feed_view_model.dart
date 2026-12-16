import 'dart:async';

import '../models/dashboard_summary.dart';
import '../models/maintenance_task.dart';
import '../repositories/maintenance_offline.dart';
import '../services/task_service.dart';
import '../utils/date_format.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class TaskFeedViewModel extends BaseViewModel {
  TaskFeedViewModel({
    required this.userId,
    required TaskService taskService,
    required MaintenanceOffline offline,
  })  : _taskService = taskService,
        _offline = offline;

  final String userId;
  final TaskService _taskService;
  final MaintenanceOffline _offline;
  StreamSubscription<void>? _changes;
  int _request = 0;

  List<MaintenanceTask> _tasks = const [];
  bool _hasLoaded = false;
  bool _hasSynced = false;
  DateTime? _lastSync;
  String? _cacheError;
  DashboardSummary? _summary;

  List<MaintenanceTask> get tasks => _tasks;
  bool get hasLoaded => _hasLoaded;
  bool get hasSynced => _hasSynced;
  bool get online => _offline.online;
  bool get syncing => _offline.status.value.syncing;
  DateTime? get lastSync => _lastSync;

  bool get needsFirstSync => _hasLoaded && !_hasSynced && _tasks.isEmpty;

  String? get error => _cacheError ?? _offline.status.value.error;

  String? get bannerMessage {
    if (_cacheError != null) return _cacheError;
    if (!online) {
      final when = _lastSync;
      if (when == null) return noInternetMessage;
      final ago = formatTimeAgo(when);
      final phrase = ago == 'Just now'
          ? 'just now'
          : (ago.endsWith('ago') ? ago : 'on $ago');
      return 'You\'re repositories. Showing tasks saved $phrase.';
    }
    return _offline.status.value.error;
  }

  DashboardSummary get summary => _summary ??= DashboardSummary.from(
        available: _tasks.where((t) => t.isAvailable).toList(),
        mine: _tasks.where((t) => t.assignedTo == userId).toList(),
      );

  void start() {
    _offline.status.addListener(_load);
    _changes = _taskService.watchTaskChanges().listen(
      (_) => _offline.requestSync(),
      onError: (Object error) => logError('TaskChanges', error),
    );
    unawaited(_load());
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final tasks = await _offline.cachedTasks();
      final synced = await _offline.hasSyncedTasks();
      final lastSync = await _offline.lastTaskSync();
      if (isDisposed || request != _request) return;
      _tasks = tasks;
      _hasSynced = synced;
      _lastSync = lastSync;
      _summary = null;
      _cacheError = null;
    } catch (error) {
      if (isDisposed || request != _request) return;
      logError('TaskCache', error);
      _cacheError = 'Could not read the tasks saved on this device.';
    }
    _hasLoaded = true;
    notifyListeners();
  }

  void retry() => unawaited(refresh());

  Future<void> refresh() async {
    await _offline.syncNow();
    await _load();
  }

  @override
  void dispose() {
    _offline.status.removeListener(_load);
    _changes?.cancel();
    super.dispose();
  }
}
