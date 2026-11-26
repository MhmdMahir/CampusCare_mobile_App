import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/app_user.dart';
import '../models/category.dart';
import '../models/report.dart';
import '../models/report_feedback.dart';
import '../models/task.dart';
import '../models/venue.dart';
import '../services/sqlite_service.dart';
import 'supabase_repositories.dart';

/// The repositories the app uses. Swap an implementation here
/// (e.g. `Repos.reports = SupabaseReportRepository()`) and every screen follows.
abstract final class Repos {
  static final changes = ValueNotifier(0);

  static ReportRepository reports = const SqfliteReportRepository();
  static TaskRepository tasks = const SqfliteTaskRepository();
  static UserRepository users = const SqfliteUserRepository();
  static CategoryRepository categories = const SqfliteCategoryRepository();
  static VenueRepository venues = const SqfliteVenueRepository();
  static NotificationRepository notifications =
      const SqfliteNotificationRepository();

  static void useSupabase() {
    reports = const SupabaseReportRepository();
    tasks = const SupabaseTaskRepository();
    users = const SupabaseUserRepository();
    categories = const SupabaseCategoryRepository();
    venues = const SupabaseVenueRepository();
    notifications = const SupabaseNotificationRepository();
  }

  static void useSqlite() {
    reports = const SqfliteReportRepository();
    tasks = const SqfliteTaskRepository();
    users = const SqfliteUserRepository();
    categories = const SqfliteCategoryRepository();
    venues = const SqfliteVenueRepository();
    notifications = const SqfliteNotificationRepository();
  }
}

// ---- Reports ----

/// Reports and their feedback. Screens use this, never the database directly.
abstract interface class ReportRepository {
  Future<List<Report>> getAll({ReportStatus? status, int? limit});
  Future<Report> getById(String id);
  Future<int> count({ReportStatus? status});
  Future<int> countByReporter(String reporterName);
  Future<String> nextId();

  /// Student/Staff: create & submit report → pending, admin notified.
  Future<void> submit(Report report);

  /// Admin: reject report → invalid, reporter notified.
  Future<void> reject(String reportId, String reason);

  /// Student/Staff: optional feedback after the report is resolved.
  Future<void> giveFeedback(ReportFeedback feedback);
  Future<ReportFeedback?> feedbackFor(String reportId);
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

// ---- Tasks ----

/// Maintenance tasks and their review workflow.
abstract interface class TaskRepository {
  Future<List<Task>> getAll({TaskStatus? status, int? limit});
  Future<int> count({TaskStatus? status});
  Future<String> nextId();

  /// Admin: approve report + create task → task open, report in progress.
  Future<void> createFromReport(Task task);

  /// Maintenance: self-assign an open task → in progress.
  Future<void> selfAssign(String taskId, String staffName);

  /// Maintenance: submit (or resubmit after rework) → pending review.
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  });

  /// Admin: approve completion → task completed, report resolved.
  Future<void> approveCompletion(String taskId);

  /// Admin: reject completion → rework, maintenance notified.
  Future<void> rejectCompletion(String taskId, String reason);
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

// ---- Users ----

abstract interface class UserRepository {
  Future<List<AppUser>> getAll({UserRole? role});
  Future<AppUser?> getByEmail(String email);

  /// Bulk create (CSV import). Returns how many were added; existing emails are skipped.
  Future<int> insertAll(List<AppUser> users);
}

class SqfliteUserRepository implements UserRepository {
  const SqfliteUserRepository();

  SqliteService get _db => SqliteService.instance;

  @override
  Future<List<AppUser>> getAll({UserRole? role}) => _db.users(role: role);

  @override
  Future<AppUser?> getByEmail(String email) => _db.userByEmail(email);

  @override
  Future<int> insertAll(List<AppUser> users) =>
      _db.insertUsers(users).then(_bump);
}

// ---- Categories ----

abstract interface class CategoryRepository {
  Future<List<ReportCategory>> getAll();
  Future<void> insert(ReportCategory category);
  Future<void> update(ReportCategory category);
  Future<void> delete(int id);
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

// ---- Venues ----

abstract interface class VenueRepository {
  Future<List<Venue>> getAll();
  Future<void> insert(Venue venue);
  Future<void> update(Venue venue);
  Future<void> delete(int id);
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

// ---- Notifications ----

/// Read side only: notifications are created by the report/task workflow.
abstract interface class NotificationRepository {
  Future<List<AppNotification>> getFor(AppUser user);
  Future<void> markRead(int id);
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

T _bump<T>(T value) {
  Repos.changes.value++;
  return value;
}
