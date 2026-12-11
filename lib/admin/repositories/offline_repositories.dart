import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/task_submission.dart';
import '../../shared/models/venue.dart';
import 'admin_offline.dart';
import 'repositories.dart';
import 'supabase_repositories.dart';

Future<Map<String, Map<String, dynamic>>> _rows(String name) async => {
  for (final r in await AdminOffline.collection(name).getAll()) r.id: r.data,
};

class OfflineReportRepository implements ReportRepository {
  const OfflineReportRepository();

  static const _remote = SupabaseReportRepository();

  Future<List<Report>> _all({
    Map<String, Object?> equals = const {},
    int? limit,
  }) async {
    final users = await _rows('admin_users');
    final categories = await _rows('admin_categories');
    final venues = await _rows('admin_venues');
    final rows = await AdminOffline.collection('admin_reports').getAll(
      equals: equals,
      orderBy: 'created_at',
      descending: true,
      limit: limit,
    );
    return [
      for (final r in rows)
        Report.fromMap({
          ...r.data,
          'reporter_name': users[r.data['reporter_id']]?['name'],
          'category_name': categories[r.data['category_id']]?['name'],
          'venue_label': venues[r.data['venue_id']] == null
              ? null
              : Venue.fromMap(venues[r.data['venue_id']]!).label,
        }),
    ];
  }

  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) =>
      _all(equals: {'status': ?status?.value}, limit: limit);

  @override
  Future<Report> getById(String id) async {
    if (AdminOffline.isActive) {
      final found = (await _all()).where((r) => r.id == id).firstOrNull;
      if (found != null) return found;
    }
    return _remote.getById(id);
  }

  @override
  Future<int> count({ReportStatus? status}) async =>
      (await _all(equals: {'status': ?status?.value})).length;

  @override
  Future<int> countByReporter(String reporterId) async =>
      (await _all(equals: {'reporter_id': reporterId})).length;

  @override
  Future<void> submit(Report report) => _remote.submit(report);

  @override
  Future<void> reject(String reportId, String reason) =>
      _remote.reject(reportId, reason);

  @override
  Future<void> giveFeedback(ReportFeedback feedback) =>
      _remote.giveFeedback(feedback);

  @override
  Future<ReportFeedback?> feedbackFor(String reportId) =>
      _remote.feedbackFor(reportId);
}

class OfflineTaskRepository implements TaskRepository {
  const OfflineTaskRepository();

  static const _remote = SupabaseTaskRepository();

  Future<List<Task>> _all({
    Map<String, Object?> equals = const {},
    int? limit,
  }) async {
    final users = await _rows('admin_users');
    final reports = await _rows('admin_reports');
    final venues = await _rows('admin_venues');
    final submissions = <Object?, List<TaskSubmission>>{};
    final submissionRows = await AdminOffline.collection(
      'admin_task_submissions',
    ).getAll(orderBy: 'submitted_at');
    for (final r in submissionRows) {
      submissions
          .putIfAbsent(r.data['task_id'], () => [])
          .add(TaskSubmission.fromMap(r.data));
    }
    final rows = await AdminOffline.collection('admin_tasks').getAll(
      equals: equals,
      orderBy: 'created_at',
      descending: true,
      limit: limit,
    );
    return [
      for (final r in rows)
        Task.fromMap({
          ...r.data,
          'report_title': reports[r.data['report_id']]?['title'],
          'location': _location(reports[r.data['report_id']], venues),
          'assignee_name': users[r.data['assigned_to']]?['name'],
        }, submissions[r.id] ?? const []),
    ];
  }

  String? _location(
    Map<String, dynamic>? report,
    Map<String, Map<String, dynamic>> venues,
  ) {
    final venue = venues[report?['venue_id']];
    return venue == null ? null : Venue.fromMap(venue).label;
  }

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) =>
      _all(equals: {'status': ?status?.value}, limit: limit);

  @override
  Future<Task> getById(String id) async {
    if (AdminOffline.isActive) {
      final found = (await _all()).where((t) => t.id == id).firstOrNull;
      if (found != null) return found;
    }
    return _remote.getById(id);
  }

  @override
  Future<int> count({TaskStatus? status}) async =>
      (await _all(equals: {'status': ?status?.value})).length;

  @override
  Future<void> createFromReport(Task task) => _remote.createFromReport(task);

  @override
  Future<void> selfAssign(String taskId, String staffId) =>
      _remote.selfAssign(taskId, staffId);

  @override
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) => _remote.submitCompletion(taskId, note: note, photoPath: photoPath);

  @override
  Future<void> approveCompletion(String taskId) =>
      _remote.approveCompletion(taskId);

  @override
  Future<void> rejectCompletion(String taskId, String reason) =>
      _remote.rejectCompletion(taskId, reason);
}

class OfflineUserRepository implements UserRepository {
  const OfflineUserRepository();

  static const _remote = SupabaseUserRepository();

  @override
  Future<List<AppUser>> getAll({UserRole? role}) async => [
    for (final r in await AdminOffline.collection(
      'admin_users',
    ).getAll(equals: {'role': ?role?.name}, orderBy: 'user_id'))
      AppUser.fromMap(r.data),
  ];

  @override
  Future<AppUser?> getByEmail(String email) async {
    if (AdminOffline.isActive) {
      final rows = await AdminOffline.collection(
        'admin_users',
      ).getAll(equals: {'email': email});
      if (rows.isNotEmpty) return AppUser.fromMap(rows.first.data);
    }
    return _remote.getByEmail(email);
  }

  @override
  Future<ImportResult> insertAll(List<AppUser> users) =>
      _remote.insertAll(users);
}

class OfflineCategoryRepository implements CategoryRepository {
  const OfflineCategoryRepository();

  static const _remote = SupabaseCategoryRepository();

  @override
  Future<List<ReportCategory>> getAll() async => [
    for (final r in await AdminOffline.collection(
      'admin_categories',
    ).getAll(orderBy: 'name'))
      ReportCategory.fromMap(r.data),
  ];

  @override
  Future<void> insert(ReportCategory category) => _remote.insert(category);

  @override
  Future<void> update(ReportCategory category) => _remote.update(category);

  @override
  Future<void> delete(String id) => _remote.delete(id);
}

class OfflineVenueRepository implements VenueRepository {
  const OfflineVenueRepository();

  static const _remote = SupabaseVenueRepository();

  @override
  Future<List<Venue>> getAll() async {
    final venues = [
      for (final r in await AdminOffline.collection('admin_venues').getAll())
        Venue.fromMap(r.data),
    ];
    venues.sort((a, b) => a.label.compareTo(b.label));
    return venues;
  }

  @override
  Future<void> insert(Venue venue) => _remote.insert(venue);

  @override
  Future<void> update(Venue venue) => _remote.update(venue);

  @override
  Future<void> delete(String id) => _remote.delete(id);
}

class OfflineNotificationRepository implements NotificationRepository {
  const OfflineNotificationRepository();

  static const _remote = SupabaseNotificationRepository();

  @override
  Future<List<AppNotification>> getFor(AppUser user) async {
    if (!AdminOffline.isActive) return _remote.getFor(user);
    return [
      for (final r in await AdminOffline.collection(
        'admin_notifications',
      ).getAll(orderBy: 'created_at', descending: true))
        AppNotification.fromMap(r.data),
    ];
  }

  @override
  Future<void> markRead(String id) => _remote.markRead(id);
}
