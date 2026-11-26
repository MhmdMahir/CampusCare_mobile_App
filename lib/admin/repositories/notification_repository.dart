import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/services/database_service.dart';

/// Read side only: notifications are created by the report/task workflow.
abstract interface class NotificationRepository {
  Future<List<AppNotification>> getFor(AppUser user);
  Future<void> markRead(int id);
}

class SqfliteNotificationRepository implements NotificationRepository {
  const SqfliteNotificationRepository();

  DatabaseService get _db => DatabaseService.instance;

  @override
  Future<List<AppNotification>> getFor(AppUser user) =>
      _db.notificationsFor(user);

  @override
  Future<void> markRead(int id) => _db.markNotificationRead(id);
}
