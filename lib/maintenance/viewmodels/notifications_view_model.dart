import 'dart:async';

import '../models/app_notification.dart';
import '../services/notification_service.dart';
import '../utils/errors.dart';
import 'base_view_model.dart';

class NotificationsViewModel extends BaseViewModel {
  NotificationsViewModel({
    required this.userId,
    required NotificationService notificationService,
    this.onReportOnly,
  }) : _service = notificationService;

  final String userId;
  final Future<void> Function(String reportId)? onReportOnly;
  final NotificationService _service;
  StreamSubscription<List<AppNotification>>? _subscription;

  List<AppNotification> _items = const [];
  bool _hasLoaded = false;
  String? _error;
  int _unreadCount = 0;

  List<AppNotification> get items => _items;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;
  int get unreadCount => _unreadCount;

  void start() {
    _subscription?.cancel();
    _error = null;
    notifyListeners();
    _subscription = _service.watchNotifications(userId).listen(
      (items) {
        _items = items;
        _unreadCount = AppNotification.unreadCount(items);
        _hasLoaded = true;
        _error = null;
        notifyListeners();
      },
      onError: (Object error) {
        logError('Notifications', error);
        _error = friendlyError(error);
        notifyListeners();
      },
    );
  }

  void retry() => start();

  Future<void> markAllRead() => _service.markAllRead(userId);

  Future<String?> open(AppNotification notification) async {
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
    _subscription?.cancel();
    super.dispose();
  }
}
