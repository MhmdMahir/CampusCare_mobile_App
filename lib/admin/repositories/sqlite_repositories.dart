import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/venue.dart';
import '../services/sqlite_service.dart';
import 'repositories.dart';

T _bump<T>(T value) {
  Repos.changes.value++;
  return value;
}

class SqfliteReportRepository implements ReportRepository {
  const SqfliteReportRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) =>
      _db.reports(status: status, limit: limit);

  @override
  Future<Report> getById(String id) => _db.report(id);

  @override
  Future<int> count({ReportStatus? status}) => _db.countReports(status: status);

  @override
  Future<int> countByReporter(String reporterName) =>
      _db.countReportsBy(reporterName);

  @override
  Future<String> nextId() => _db.nextReportId();

  @override
  Future<void> submit(Report report) => _db.submitReport(report).then(_bump);

  @override
  Future<void> reject(String reportId, String reason) =>
      _db.rejectReport(reportId, reason).then(_bump);

  @override
  Future<void> giveFeedback(ReportFeedback feedback) =>
      _db.insertFeedback(feedback).then(_bump);

  @override
  Future<ReportFeedback?> feedbackFor(String reportId) =>
      _db.feedbackFor(reportId);
}

class SqfliteTaskRepository implements TaskRepository {
  const SqfliteTaskRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) =>
      _db.tasks(status: status, limit: limit);

  @override
  Future<int> count({TaskStatus? status}) => _db.countTasks(status: status);

  @override
  Future<String> nextId() => _db.nextTaskId();

  @override
  Future<void> createFromReport(Task task) =>
      _db.approveReportWithTask(task).then(_bump);

  @override
  Future<void> selfAssign(String taskId, String staffName) =>
      _db.selfAssignTask(taskId, staffName).then(_bump);

  @override
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) => _db
      .submitTaskCompletion(taskId, note: note, photoPath: photoPath)
      .then(_bump);

  @override
  Future<void> approveCompletion(String taskId) =>
      _db.approveTaskCompletion(taskId).then(_bump);

  @override
  Future<void> rejectCompletion(String taskId, String reason) =>
      _db.rejectTaskCompletion(taskId, reason).then(_bump);
}

class SqfliteUserRepository implements UserRepository {
  const SqfliteUserRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<AppUser>> getAll({UserRole? role}) => _db.users(role: role);

  @override
  Future<AppUser?> getByEmail(String email) => _db.userByEmail(email);

  @override
  Future<ImportResult> insertAll(List<AppUser> users) async {
    final fresh = <AppUser>[];
    final skipped = <String>[];
    for (final u in users) {
      if (await _db.userByEmail(u.email) == null) {
        fresh.add(u);
      } else {
        skipped.add(u.campusId ?? '');
      }
    }
    final created = await _db.insertUsers(fresh);
    return _bump((created: created, skipped: skipped));
  }
}

class SqfliteCategoryRepository implements CategoryRepository {
  const SqfliteCategoryRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<ReportCategory>> getAll() => _db.categories();

  @override
  Future<void> insert(ReportCategory category) =>
      _db.insertCategory(category).then(_bump);

  @override
  Future<void> update(ReportCategory category) =>
      _db.updateCategory(category).then(_bump);

  @override
  Future<void> delete(int id) => _db.deleteCategory(id).then(_bump);
}

class SqfliteVenueRepository implements VenueRepository {
  const SqfliteVenueRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<Venue>> getAll() => _db.venues();

  @override
  Future<void> insert(Venue venue) => _db.insertVenue(venue).then(_bump);

  @override
  Future<void> update(Venue venue) => _db.updateVenue(venue).then(_bump);

  @override
  Future<void> delete(int id) => _db.deleteVenue(id).then(_bump);
}

class SqfliteNotificationRepository implements NotificationRepository {
  const SqfliteNotificationRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<AppNotification>> getFor(AppUser user) =>
      _db.notificationsFor(user);

  @override
  Future<void> markRead(int id) => _db.markNotificationRead(id).then(_bump);
}
