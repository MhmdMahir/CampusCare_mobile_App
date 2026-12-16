import 'dart:async';

import '../models/app_notification.dart';
import '../repositories/maintenance_offline.dart';
import '../services/notification_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class NotificationsViewModel extends BaseViewModel {
  NotificationsViewModel({
    required this.userId,
    required NotificationService notificationService,
    this.onReportOnly,
    MaintenanceOffline? offline,
  })  : _service = notificationService,
        _offline = offline;

  final String userId;
  final Future<void> Function(String reportId)? onReportOnly;
  final NotificationService _service;
  final MaintenanceOffline? _offline;
  StreamSubscription<List<AppNotification>>? _subscription;
  StreamSubscription<void>? _changes;
  Completer<void>? _refreshCompleter;
  int _request = 0;

  List<AppNotification> _items = const [];
  bool _hasLoaded = false;
  String? _error;
  int _unreadCount = 0;

  List<AppNotification> get items => _items;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;
  int get unreadCount => _unreadCount;

  void start() {
    final offline = _offline;
    if (offline == null) {
      _startLive();
      return;
    }
    offline.status.addListener(_loadCached);
    _changes = _service.watchChanges(userId).listen(
      (_) => offline.requestSync(),
      onError: (Object error) => logError('NotificationChanges', error),
    );
    unawaited(_loadCached());
  }

  void _startLive() {
    _subscription?.cancel();
    _error = null;
    notifyListeners();
    _subscription = _service.watchNotifications(userId).listen(
      (items) {
        _setItems(items);
        _hasLoaded = true;
        _error = null;
        notifyListeners();
        _finishRefresh();
      },
      onError: (Object error) {
        logError('Notifications', error);
        _error = friendlyError(error);
        notifyListeners();
        _finishRefresh();
      },
    );
  }

  void _setItems(List<AppNotification> items) {
    _items = items;
    _unreadCount = AppNotification.unreadCount(items);
  }

  Future<void> _loadCached() async {
    final offline = _offline!;
    final request = ++_request;
    try {
      final items = await offline.cachedNotifications();
      final synced = await offline.hasSyncedNotifications();
      if (isDisposed || request != _request) return;
      _setItems(items);
      _hasLoaded = synced || items.isNotEmpty;
      _error = offline.online
          ? offline.status.value.error
          : (_hasLoaded
              ? 'You\'re repositories. Showing saved notifications.'
              : noInternetMessage);
    } catch (error) {
      if (isDisposed || request != _request) return;
      logError('NotificationCache', error);
      _error = 'Could not read the notifications saved on this device.';
    }
    notifyListeners();
  }

  void retry() {
    if (_offline == null) {
      _startLive();
    } else {
      unawaited(refresh());
    }
  }

  Future<void> refresh() async {
    final offline = _offline;
    if (offline != null) {
      await offline.syncNow();
      await _loadCached();
      return;
    }
    _finishRefresh();
    final completer = Completer<void>();
    _refreshCompleter = completer;
    _startLive();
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

  Future<void> markAllRead() async {
    await _service.markAllRead(userId);
    final offline = _offline;
    if (offline == null) return;
    for (final item in _items.where((n) => !n.isRead)) {
      await offline.markNotificationRead(item.id);
    }
  }

  Future<String?> open(AppNotification notification) async {
    final offline = _offline;
    if (offline == null) return _openLive(notification);

    if (!notification.isRead) {
      try {
        await _service.markRead(notification.id);
        await offline.markNotificationRead(notification.id);
      } catch (error) {
        logError('MarkRead', error);
      }
    }
    final reportId = notification.reportId;
    if (reportId == null) return null;
    var taskId = await offline.cachedTaskIdForReport(reportId);
    if (taskId == null && offline.online) {
      taskId = await _service.findTaskIdForReport(reportId);
    }
    if (taskId == null) {
      if (onReportOnly != null) {
        await onReportOnly!(reportId);
        return null;
      }
      throw AppException(
        offline.online
            ? 'This task is no longer available.'
            : 'This task isn\'t saved on this device yet. '
                'Connect to the internet to open it.',
      );
    }
    return taskId;
  }

  Future<String?> _openLive(AppNotification notification) async {
    if (!notification.isRead) await _service.markRead(notification.id);
    final reportId = notification.reportId;
    if (reportId == null) return null;
    final taskId = await _service.findTaskIdForReport(reportId);
    if (taskId == null) {
      if (onReportOnly == null) {
        throw const AppException('This task is no longer available.');
      }
      await onReportOnly!(reportId);
      return null;
    }
    return taskId;
  }

  @override
  void dispose() {
    _finishRefresh();
    _offline?.status.removeListener(_loadCached);
    _subscription?.cancel();
    _changes?.cancel();
    super.dispose();
  }
}
