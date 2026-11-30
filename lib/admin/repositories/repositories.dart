import 'package:flutter/foundation.dart';

import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/venue.dart';
import 'sqlite_repositories.dart';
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

// ---- Users ----

typedef ImportResult = ({int created, List<String> skipped});

abstract interface class UserRepository {
  Future<List<AppUser>> getAll({UserRole? role});
  Future<AppUser?> getByEmail(String email);

  Future<ImportResult> insertAll(List<AppUser> users);
}

// ---- Categories ----

abstract interface class CategoryRepository {
  Future<List<ReportCategory>> getAll();
  Future<void> insert(ReportCategory category);
  Future<void> update(ReportCategory category);
  Future<void> delete(int id);
}

// ---- Venues ----

abstract interface class VenueRepository {
  Future<List<Venue>> getAll();
  Future<void> insert(Venue venue);
  Future<void> update(Venue venue);
  Future<void> delete(int id);
}

// ---- Notifications ----

/// Read side only: notifications are created by the report/task workflow.
abstract interface class NotificationRepository {
  Future<List<AppNotification>> getFor(AppUser user);
  Future<void> markRead(int id);
}
