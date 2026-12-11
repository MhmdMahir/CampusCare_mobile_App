import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/model_utils.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/task_submission.dart';
import '../../shared/models/venue.dart';
import '../../shared/services/firebase_push_notification_service.dart';
import 'repositories.dart';

SupabaseClient get _db => Supabase.instance.client;

void _changed() => Repos.changes.value++;

String _now() => DateTime.now().toIso8601String();

String? _venueLabel(Object? venue) {
  final v = venue as Map<String, dynamic>?;
  return v == null
      ? null
      : Venue.labelOf(
          v['building'] as String,
          v['floor'] as String?,
          v['room_code'] as String?,
        );
}

const _reportSelect =
    '*, reporter:users!reports_reporter_id_fkey(name), categories(name), '
    'venues(building, floor, room_code)';

Report _report(Map<String, dynamic> row) => Report.fromMap({
  ...row,
  'reporter_name': (row['reporter'] as Map?)?['name'],
  'category_name': (row['categories'] as Map?)?['name'],
  'venue_label': _venueLabel(row['venues']),
});

const _taskSelect =
    '*, assignee:users!tasks_assigned_to_fkey(name), '
    'reports(title, venues(building, floor, room_code)), task_submissions(*)';

Task _task(Map<String, dynamic> row) {
  final report = row['reports'] as Map<String, dynamic>?;
  return Task.fromMap(
    {
      ...row,
      'report_title': report?['title'],
      'location': _venueLabel(report?['venues']),
      'assignee_name': (row['assignee'] as Map?)?['name'],
    },
    [
      for (final s in row['task_submissions'] as List)
        TaskSubmission.fromMap(Map<String, Object?>.from(s as Map)),
    ],
  );
}

Future<void> _notify(
  String recipientId,
  NotificationType type,
  String message, {
  String? reportId,
  String? taskId,
}) async {
  await _db.from('notifications').insert({
    'recipient_id': recipientId,
    'report_id': reportId,
    'type': type.name,
    'message': message,
  });
  await pushNotification(
    recipientIds: [recipientId],
    title: 'Campus Care',
    body: message,
    taskId: taskId,
  );
}

Future<void> _notifyRole(
  UserRole role,
  NotificationType type,
  String message, {
  String? reportId,
  String? taskId,
}) async {
  final rows = await _db.from('users').select('user_id').eq('role', role.name);
  if (rows.isEmpty) return;
  await _db.from('notifications').insert([
    for (final r in rows)
      {
        'recipient_id': r['user_id'],
        'report_id': reportId,
        'type': type.name,
        'message': message,
      },
  ]);
  await pushNotification(
    role: role,
    title: 'Campus Care',
    body: message,
    taskId: taskId,
  );
}

Future<void> _notifyReporter(
  String reportId,
  NotificationType type,
  String message,
) async {
  final report = await _db
      .from('reports')
      .select('reporter_id')
      .eq('report_id', reportId)
      .single();
  await _notify(
    report['reporter_id'] as String,
    type,
    message,
    reportId: reportId,
  );
}

Future<String> _reportTitle(String reportId) async =>
    (await _db
            .from('reports')
            .select('title')
            .eq('report_id', reportId)
            .single())['title']
        as String;

Future<void> _setReportStatus(
  String id,
  ReportStatus status, {
  String? reason,
  String? reviewedBy,
}) => _db
    .from('reports')
    .update({
      'status': status.value,
      'rejection_reason': ?reason,
      'reviewed_by': ?reviewedBy,
      'updated_at': _now(),
    })
    .eq('report_id', id);

class SupabaseReportRepository implements ReportRepository {
  const SupabaseReportRepository();

  @override
  Future<List<Report>> getAll({ReportStatus? status, int? limit}) async {
    var q = _db.from('reports').select(_reportSelect);
    if (status != null) q = q.eq('status', status.value);
    final ordered = q.order('created_at', ascending: false);
    final rows = await (limit == null ? ordered : ordered.limit(limit));
    return [for (final r in rows) _report(r)];
  }

  @override
  Future<Report> getById(String id) async => _report(
    await _db
        .from('reports')
        .select(_reportSelect)
        .eq('report_id', id)
        .single(),
  );

  @override
  Future<int> count({ReportStatus? status}) async {
    var q = _db.from('reports').count();
    if (status != null) q = q.eq('status', status.value);
    return await q;
  }

  @override
  Future<int> countByReporter(String reporterId) =>
      _db.from('reports').count().eq('reporter_id', reporterId);

  @override
  Future<void> submit(Report report) async {
    await _db.from('reports').insert(report.toMap());
    await _notifyRole(
      UserRole.admin,
      NotificationType.newReport,
      'New report: ${report.title}',
      reportId: report.id,
    );
    _changed();
  }

  @override
  Future<void> reject(String reportId, String reason) async {
    await _setReportStatus(reportId, ReportStatus.invalid, reason: reason);
    await _notifyReporter(
      reportId,
      NotificationType.reportInvalid,
      'Your report was rejected: $reason',
    );
    _changed();
  }

  @override
  Future<void> giveFeedback(ReportFeedback feedback) async {
    await _db
        .from('feedback')
        .upsert({...feedback.toMap()}..remove('id'), onConflict: 'report_id');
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

  @override
  Future<List<Task>> getAll({TaskStatus? status, int? limit}) async {
    var q = _db.from('tasks').select(_taskSelect);
    if (status != null) q = q.eq('status', status.value);
    final ordered = q.order('created_at', ascending: false);
    final rows = await (limit == null ? ordered : ordered.limit(limit));
    return [for (final r in rows) _task(r)];
  }

  @override
  Future<Task> getById(String id) async => _task(
    await _db.from('tasks').select(_taskSelect).eq('task_id', id).single(),
  );

  @override
  Future<int> count({TaskStatus? status}) async {
    var q = _db.from('tasks').count();
    if (status != null) q = q.eq('status', status.value);
    return await q;
  }

  @override
  Future<void> createFromReport(Task task) async {
    final status = task.assignedTo == null
        ? TaskStatus.open
        : TaskStatus.assigned;
    await _db.from('tasks').insert({...task.toMap(), 'status': status.value});
    await _setReportStatus(
      task.reportId,
      ReportStatus.inProgress,
      reviewedBy: task.createdBy,
    );
    final title = await _reportTitle(task.reportId);
    await _notifyRole(
      UserRole.maintenance,
      NotificationType.taskCreated,
      'New task: $title',
      reportId: task.reportId,
    );
    await _notifyReporter(
      task.reportId,
      NotificationType.taskCreated,
      'Your report "$title" was approved and is being fixed.',
    );
    _changed();
  }

  @override
  Future<void> selfAssign(String taskId, String staffId) async {
    await _db
        .from('tasks')
        .update({'assigned_to': staffId, 'status': TaskStatus.assigned.value})
        .eq('task_id', taskId)
        .eq('status', TaskStatus.open.value);
    _changed();
  }

  @override
  Future<void> submitCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) async {
    final task = await _db
        .from('tasks')
        .select('assigned_to, report_id')
        .eq('task_id', taskId)
        .single();
    final assignee = task['assigned_to'] as String?;
    if (assignee == null) throw StateError('Task is not assigned');
    await _db
        .from('task_submissions')
        .insert(
          TaskSubmission(
            id: newId(),
            taskId: taskId,
            submittedBy: assignee,
            details: note,
            photoUrl: photoPath,
            submittedAt: DateTime.now(),
          ).toMap(),
        );
    await _db
        .from('tasks')
        .update({'status': TaskStatus.pendingReview.value})
        .eq('task_id', taskId);
    await _notifyRole(
      UserRole.admin,
      NotificationType.completionSubmitted,
      'A task is waiting for review.',
      reportId: task['report_id'] as String,
      taskId: taskId,
    );
    _changed();
  }

  @override
  Future<void> approveCompletion(String taskId) async {
    final now = _now();
    final task = await _db
        .from('tasks')
        .update({'status': TaskStatus.completed.value, 'completed_at': now})
        .eq('task_id', taskId)
        .select('assigned_to, report_id')
        .single();
    await _db
        .from('task_submissions')
        .update({'status': SubmissionStatus.approved.name, 'reviewed_at': now})
        .eq('task_id', taskId)
        .eq('status', SubmissionStatus.pending.name);
    final reportId = task['report_id'] as String;
    await _setReportStatus(reportId, ReportStatus.resolved);
    await _notifyReporter(
      reportId,
      NotificationType.reportResolved,
      'Your report has been resolved.',
    );
    final assignee = task['assigned_to'] as String?;
    if (assignee != null) {
      await _notify(
        assignee,
        NotificationType.reportResolved,
        'Your completed task was approved.',
        reportId: reportId,
        taskId: taskId,
      );
    }
    _changed();
  }

  @override
  Future<void> rejectCompletion(String taskId, String reason) async {
    final task = await _db
        .from('tasks')
        .update({'status': TaskStatus.rework.value})
        .eq('task_id', taskId)
        .select('assigned_to, report_id')
        .single();
    await _db
        .from('task_submissions')
        .update({
          'status': SubmissionStatus.rejected.name,
          'rejection_reason': reason,
          'reviewed_at': _now(),
        })
        .eq('task_id', taskId)
        .eq('status', SubmissionStatus.pending.name);
    final assignee = task['assigned_to'] as String?;
    if (assignee != null) {
      await _notify(
        assignee,
        NotificationType.taskRework,
        'A task needs rework: $reason',
        reportId: task['report_id'] as String,
        taskId: taskId,
      );
    }
    _changed();
  }
}

class SupabaseUserRepository implements UserRepository {
  const SupabaseUserRepository();

  @override
  Future<List<AppUser>> getAll({UserRole? role}) async {
    var q = _db.from('users').select();
    if (role != null) q = q.eq('role', role.name);
    final rows = await q.order('user_id');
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
            {'user_id': u.userId, 'name': u.name, 'role': u.role.name},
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
    final rows = await _db.from('categories').select().order('name');
    return [for (final r in rows) ReportCategory.fromMap(r)];
  }

  @override
  Future<void> insert(ReportCategory category) async {
    await _db.from('categories').insert(category.toMap());
    _changed();
  }

  @override
  Future<void> update(ReportCategory category) async {
    await _db
        .from('categories')
        .update(category.toMap())
        .eq('category_id', category.id);
    _changed();
  }

  @override
  Future<void> delete(String id) async {
    await _db.from('categories').delete().eq('category_id', id);
    _changed();
  }
}

class SupabaseVenueRepository implements VenueRepository {
  const SupabaseVenueRepository();

  @override
  Future<List<Venue>> getAll() async {
    final rows = await _db
        .from('venues')
        .select()
        .order('building')
        .order('floor')
        .order('room_code');
    return [for (final r in rows) Venue.fromMap(r)];
  }

  @override
  Future<void> insert(Venue venue) async {
    await _db.from('venues').insert(venue.toMap());
    _changed();
  }

  @override
  Future<void> update(Venue venue) async {
    await _db.from('venues').update(venue.toMap()).eq('venue_id', venue.id);
    _changed();
  }

  @override
  Future<void> delete(String id) async {
    await _db.from('venues').delete().eq('venue_id', id);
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
        .eq('recipient_id', user.userId)
        .order('created_at', ascending: false);
    return [for (final r in rows) AppNotification.fromMap(r)];
  }

  @override
  Future<void> markRead(String id) async {
    await _db
        .from('notifications')
        .update({'is_read': true})
        .eq('notification_id', id);
    _changed();
  }
}
