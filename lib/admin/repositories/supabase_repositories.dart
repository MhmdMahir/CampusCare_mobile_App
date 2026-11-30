import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/venue.dart';
import 'repositories.dart';

const supabaseSchema = 'zhenyu-dev-test';

SupabaseQuerySchema get _db => Supabase.instance.client.schema(supabaseSchema);

void _changed() => Repos.changes.value++;

Map<String, Object?> _withoutId(Map<String, Object?> m) => {...m}..remove('id');

Future<String> _nextId(String table, String prefix) async {
  final row = await _db
      .from(table)
      .select('id')
      .order('id', ascending: false)
      .limit(1)
      .maybeSingle();
  final last = row?['id'] as String?;
  final n = last == null ? 1 : int.parse(last.substring(2)) + 1;
  return '$prefix-${n.toString().padLeft(4, '0')}';
}

Future<void> _notify(AppNotification n) =>
    _db.from('notifications').insert(_withoutId(n.toMap()));

Future<String?> _emailOf(String name) async {
  final row = await _db
      .from('users')
      .select('email')
      .eq('name', name)
      .limit(1)
      .maybeSingle();
  return row?['email'] as String?;
}

Future<void> _notifyReporter(
  String reportId,
  NotificationType type,
  String message, {
  String? taskId,
}) async {
  final report = await _db
      .from('reports')
      .select('reported_by')
      .eq('id', reportId)
      .single();
  final email = await _emailOf(report['reported_by'] as String);
  if (email == null) return;
  await _notify(
    AppNotification(
      type: type,
      recipientEmail: email,
      message: message,
      reportId: reportId,
      taskId: taskId,
      createdAt: DateTime.now(),
    ),
  );
}

Future<void> _setReportStatus(String id, ReportStatus status) =>
    _db.from('reports').update({'status': status.name}).eq('id', id);

class SupabaseReportRepository implements ReportRepository {
  const SupabaseReportRepository();

  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) async {
    var q = _db.from('reports').select();
    if (status != null) q = q.eq('status', status.name);
    final ordered = q.order('submitted_at', ascending: false);
    final rows = await (limit == null ? ordered : ordered.limit(limit));
    return [for (final r in rows) Report.fromMap(r)];
  }

  @override
  Future<Report> getById(String id) async =>
      Report.fromMap(await _db.from('reports').select().eq('id', id).single());

  @override
  Future<int> count({ReportStatus? status}) async {
    var q = _db.from('reports').count();
    if (status != null) q = q.eq('status', status.name);
    return await q;
  }

  @override
  Future<int> countByReporter(String reporterName) =>
      _db.from('reports').count().eq('reported_by', reporterName);

  @override
  Future<String> nextId() => _nextId('reports', 'R');

  @override
  Future<void> submit(Report report) async {
    await _db.from('reports').insert(report.toMap());
    await _notify(
      AppNotification(
        type: NotificationType.newReport,
        recipientRole: UserRole.admin,
        message: 'New report ${report.id}: ${report.title}',
        reportId: report.id,
        createdAt: DateTime.now(),
      ),
    );
    _changed();
  }

  @override
  Future<void> reject(String reportId, String reason) async {
    await _db
        .from('reports')
        .update({'status': ReportStatus.invalid.name, 'reject_reason': reason})
        .eq('id', reportId);
    await _notifyReporter(
      reportId,
      NotificationType.reportInvalid,
      'Your report $reportId was rejected: $reason',
    );
    _changed();
  }

  @override
  Future<void> giveFeedback(ReportFeedback feedback) async {
    await _db
        .from('feedback')
        .upsert(_withoutId(feedback.toMap()), onConflict: 'report_id');
    _changed();
  }

  @override
  Future<ReportFeedback?> feedbackFor(String reportId) async {
    final row = await _db
        .from('feedback')
        .select()
        .eq('report_id', reportId)
        .maybeSingle();
    return row == null ? null : ReportFeedback.fromMap(row);
  }
}

class SupabaseTaskRepository implements TaskRepository {
  const SupabaseTaskRepository();

  static Task _fromRow(Map<String, dynamic> row) {
    final report = row['reports'] as Map<String, dynamic>?;
    final room = report?['room'] as String?;
    return Task.fromMap({
      ...row,
      'report_title': report?['title'],
      'location': report == null
          ? null
          : '${report['venue']}${room == null ? '' : ' · $room'}',
    });
  }

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) async {
    var q = _db.from('tasks').select('*, reports(title, venue, room)');
    if (status != null) q = q.eq('status', status.name);
    final ordered = q.order('id', ascending: false);
    final rows = await (limit == null ? ordered : ordered.limit(limit));
    return [for (final r in rows) _fromRow(r)];
  }

  @override
  Future<int> count({TaskStatus? status}) async {
    var q = _db.from('tasks').count();
    if (status != null) q = q.eq('status', status.name);
    return await q;
  }

  @override
  Future<String> nextId() => _nextId('tasks', 'T');

  @override
  Future<void> createFromReport(Task task) async {
    final status = task.assignee == null
        ? TaskStatus.open
        : TaskStatus.inProgress;
    await _db.from('tasks').insert({...task.toMap(), 'status': status.name});
    await _setReportStatus(task.reportId, ReportStatus.inProgress);
    await _notify(
      AppNotification(
        type: NotificationType.taskCreated,
        recipientRole: UserRole.maintenance,
        message: 'New task ${task.id}: ${task.title}',
        reportId: task.reportId,
        taskId: task.id,
        createdAt: DateTime.now(),
      ),
    );
    await _notifyReporter(
      task.reportId,
      NotificationType.taskCreated,
      'Your report ${task.reportId} was approved and is being fixed.',
      taskId: task.id,
    );
    _changed();
  }

  @override
  Future<void> selfAssign(String taskId, String staffName) async {
    await _db
        .from('tasks')
        .update({'assignee': staffName, 'status': TaskStatus.inProgress.name})
        .eq('id', taskId)
        .eq('status', TaskStatus.open.name);
    _changed();
  }

  @override
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) async {
    await _db
        .from('tasks')
        .update({
          'status': TaskStatus.pendingReview.name,
          'completion_note': note,
          'completion_photo_path': photoPath,
          'submitted_at': DateTime.now().toIso8601String(),
          'reject_reason': null,
        })
        .eq('id', taskId);
    await _notify(
      AppNotification(
        type: NotificationType.completionSubmitted,
        recipientRole: UserRole.admin,
        message: 'Task $taskId is waiting for review.',
        taskId: taskId,
        createdAt: DateTime.now(),
      ),
    );
    _changed();
  }

  @override
  Future<void> approveCompletion(String taskId) async {
    final task = await _db
        .from('tasks')
        .update({'status': TaskStatus.completed.name})
        .eq('id', taskId)
        .select('report_id')
        .single();
    final reportId = task['report_id'] as String;
    await _setReportStatus(reportId, ReportStatus.resolved);
    await _notifyReporter(
      reportId,
      NotificationType.reportResolved,
      'Your report $reportId has been resolved.',
      taskId: taskId,
    );
    _changed();
  }

  @override
  Future<void> rejectCompletion(String taskId, String reason) async {
    final task = await _db
        .from('tasks')
        .update({'status': TaskStatus.rework.name, 'reject_reason': reason})
        .eq('id', taskId)
        .select('assignee')
        .single();
    final assignee = task['assignee'] as String?;
    await _notify(
      AppNotification(
        type: NotificationType.taskRework,
        recipientEmail: assignee == null ? null : await _emailOf(assignee),
        recipientRole: UserRole.maintenance,
        message: 'Task $taskId needs rework: $reason',
        taskId: taskId,
        createdAt: DateTime.now(),
      ),
    );
    _changed();
  }
}

class SupabaseUserRepository implements UserRepository {
  const SupabaseUserRepository();

  @override
  Future<List<AppUser>> getAll({UserRole? role}) async {
    var q = _db.from('users').select();
    if (role != null) q = q.eq('role', role.name);
    final rows = await q.order('id');
    return [for (final r in rows) AppUser.fromMap(r)];
  }

  @override
  Future<AppUser?> getByEmail(String email) async {
    final row = await _db
        .from('users')
        .select()
        .eq('email', email)
        .maybeSingle();
    return row == null ? null : AppUser.fromMap(row);
  }

  @override
  Future<ImportResult> insertAll(List<AppUser> users) async {
    if (users.isEmpty) return (created: 0, skipped: <String>[]);
    final res = await _db.rpc(
      'import_accounts',
      params: {
        'rows': [
          for (final u in users)
            {
              'campus_id': u.campusId,
              'name': u.name,
              'role': u.role.name,
              'faculty': u.faculty,
              'department': u.department,
            },
        ],
      },
    );
    _changed();
    final map = res as Map<String, dynamic>;
    return (
      created: map['created'] as int,
      skipped: List<String>.from(map['skipped'] as List),
    );
  }
}

class SupabaseCategoryRepository implements CategoryRepository {
  const SupabaseCategoryRepository();

  @override
  Future<List<ReportCategory>> getAll() async {
    final rows = await _db.from('categories').select().order('id');
    return [for (final r in rows) ReportCategory.fromMap(r)];
  }

  @override
  Future<void> insert(ReportCategory category) async {
    await _db.from('categories').insert(_withoutId(category.toMap()));
    _changed();
  }

  @override
  Future<void> update(ReportCategory category) async {
    await _db
        .from('categories')
        .update(_withoutId(category.toMap()))
        .eq('id', category.id!);
    _changed();
  }

  @override
  Future<void> delete(int id) async {
    await _db.from('categories').delete().eq('id', id);
    _changed();
  }
}

class SupabaseVenueRepository implements VenueRepository {
  const SupabaseVenueRepository();

  @override
  Future<List<Venue>> getAll() async {
    final rows = await _db.from('venues').select().order('id');
    return [for (final r in rows) Venue.fromMap(r)];
  }

  @override
  Future<void> insert(Venue venue) async {
    await _db.from('venues').insert(_withoutId(venue.toMap()));
    _changed();
  }

  @override
  Future<void> update(Venue venue) async {
    await _db
        .from('venues')
        .update(_withoutId(venue.toMap()))
        .eq('id', venue.id!);
    _changed();
  }

  @override
  Future<void> delete(int id) async {
    await _db.from('venues').delete().eq('id', id);
    _changed();
  }
}

class SupabaseNotificationRepository implements NotificationRepository {
  const SupabaseNotificationRepository();

  @override
  Future<List<AppNotification>> getFor(AppUser user) async {
    final rows = await _db
        .from('notifications')
        .select()
        .or(
          'recipient_email.eq."${user.email}",'
          'and(recipient_email.is.null,recipient_role.eq.${user.role.name})',
        )
        .order('created_at', ascending: false);
    return [for (final r in rows) AppNotification.fromMap(r)];
  }

  @override
  Future<void> markRead(int id) async {
    await _db.from('notifications').update({'read': 1}).eq('id', id);
    _changed();
  }
}
