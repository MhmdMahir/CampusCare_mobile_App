import 'category_repository.dart';
import 'notification_repository.dart';
import 'report_repository.dart';
import 'task_repository.dart';
import 'user_repository.dart';
import 'venue_repository.dart';

export 'category_repository.dart';
export 'notification_repository.dart';
export 'report_repository.dart';
export 'task_repository.dart';
export 'user_repository.dart';
export 'venue_repository.dart';

/// The repositories the app uses. Swap an implementation here
/// (e.g. `Repos.reports = SupabaseReportRepository()`) and every screen follows.
abstract final class Repos {
  static ReportRepository reports = const SqfliteReportRepository();
  static TaskRepository tasks = const SqfliteTaskRepository();
  static UserRepository users = const SqfliteUserRepository();
  static CategoryRepository categories = const SqfliteCategoryRepository();
  static VenueRepository venues = const SqfliteVenueRepository();
  static NotificationRepository notifications =
      const SqfliteNotificationRepository();
}
