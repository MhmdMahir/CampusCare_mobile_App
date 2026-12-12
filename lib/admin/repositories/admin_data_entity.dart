import 'dart:async';
import '../../shared/models/app_user.dart';
import '../models/category.dart';
import '../models/report.dart';
import '../models/task.dart';
import '../models/task_submission.dart';
import '../models/venue.dart';
import 'admin_session.dart';

abstract final class AdminDataEntity {
  static Future<Map<String, dynamic>> _one(
    String table,
    String key,
    String id,
    String select,
  ) async {
    final rows =
        await AdminSession.direct.sendJson(
              '/rest/v1/$table',
              token: AdminSession.token,
              query: {'select': select, key: 'eq.$id'},
            )
            as List;
    if (rows.isEmpty) throw StateError('Record not found.');
    return rows.first as Map<String, dynamic>;
  }

  static String? _venueLabel(Object? venue) {
    final v = venue as Map<String, dynamic>?;
    return v == null
        ? null
        : Venue.labelOf(
            v['building'] as String,
            v['floor'] as String?,
            v['room_code'] as String?,
          );
  }

  static Report _reportFromRow(Map<String, dynamic> row) => Report.fromMap({
    ...row,
    'reporter_name': (row['reporter'] as Map?)?['name'],
    'category_name': (row['categories'] as Map?)?['name'],
    'venue_label': _venueLabel(row['venues']),
  });

  static Task _taskFromRow(Map<String, dynamic> row) {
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

  static Future<Map<String, Map<String, dynamic>>> _rows(String name) async => {
    for (final r in await AdminSession.collection(name).getAll()) r.id: r.data,
  };

  static Future<List<Report>> _reports({
    Map<String, Object?> equals = const {},
    int? limit,
  }) async {
    final userRows = await _rows('admin_users');
    final categoryRows = await _rows('admin_categories');
    final venueRows = await _rows('admin_venues');
    final rows = await AdminSession.collection('admin_reports').getAll(
      equals: equals,
      orderBy: 'created_at',
      descending: true,
      limit: limit,
    );
    return [
      for (final r in rows)
        Report.fromMap({
          ...r.data,
          'reporter_name': userRows[r.data['reporter_id']]?['name'],
          'category_name': categoryRows[r.data['category_id']]?['name'],
          'venue_label': venueRows[r.data['venue_id']] == null
              ? null
              : Venue.fromMap(venueRows[r.data['venue_id']]!).label,
        }),
    ];
  }

  static Future<List<Report>> reports({ReportStatus? status, int? limit}) =>
      _reports(equals: {'status': ?status?.value}, limit: limit);

  static Future<Report> report(String id) async {
    if (AdminSession.isActive) {
      final found = (await _reports()).where((r) => r.id == id).firstOrNull;
      if (found != null) return found;
    }
    return _reportFromRow(
      await _one(
        'reports',
        'report_id',
        id,
        '*, reporter:users!reports_reporter_id_fkey(name), categories(name), '
            'venues(building, floor, room_code)',
      ),
    );
  }

  static Future<int> reportCount({ReportStatus? status}) async =>
      (await _reports(equals: {'status': ?status?.value})).length;

  static Future<List<Task>> _tasks({
    Map<String, Object?> equals = const {},
    int? limit,
  }) async {
    final userRows = await _rows('admin_users');
    final reportRows = await _rows('admin_reports');
    final venueRows = await _rows('admin_venues');
    final submissions = <Object?, List<TaskSubmission>>{};
    final submissionRows = await AdminSession.collection(
      'admin_task_submissions',
    ).getAll(orderBy: 'submitted_at');
    for (final r in submissionRows) {
      submissions
          .putIfAbsent(r.data['task_id'], () => [])
          .add(TaskSubmission.fromMap(r.data));
    }
    final rows = await AdminSession.collection('admin_tasks').getAll(
      equals: equals,
      orderBy: 'created_at',
      descending: true,
      limit: limit,
    );
    return [
      for (final r in rows)
        Task.fromMap({
          ...r.data,
          'report_title': reportRows[r.data['report_id']]?['title'],
          'location': _location(reportRows[r.data['report_id']], venueRows),
          'assignee_name': userRows[r.data['assigned_to']]?['name'],
        }, submissions[r.id] ?? const []),
    ];
  }

  static String? _location(
    Map<String, dynamic>? report,
    Map<String, Map<String, dynamic>> venueRows,
  ) {
    final venue = venueRows[report?['venue_id']];
    return venue == null ? null : Venue.fromMap(venue).label;
  }

  static Future<List<Task>> tasks({TaskStatus? status, int? limit}) =>
      _tasks(equals: {'status': ?status?.value}, limit: limit);

  static Future<Task> task(String id) async {
    if (AdminSession.isActive) {
      final found = (await _tasks()).where((t) => t.id == id).firstOrNull;
      if (found != null) return found;
    }
    return _taskFromRow(
      await _one(
        'tasks',
        'task_id',
        id,
        '*, assignee:users!tasks_assigned_to_fkey(name), '
            'reports(title, venues(building, floor, room_code)), '
            'task_submissions(*)',
      ),
    );
  }

  static Future<int> taskCount({TaskStatus? status}) async =>
      (await _tasks(equals: {'status': ?status?.value})).length;

  static Future<List<AppUser>> users({UserRole? role}) async => [
    for (final r in await AdminSession.collection(
      'admin_users',
    ).getAll(equals: {'role': ?role?.name}, orderBy: 'user_id'))
      AppUser.fromMap(r.data),
  ];

  static Future<AppUser?> userByEmail(String email) async {
    if (AdminSession.isActive) {
      final rows = await AdminSession.collection(
        'admin_users',
      ).getAll(equals: {'email': email});
      if (rows.isNotEmpty) return AppUser.fromMap(rows.first.data);
    }
    final rows = await AdminSession.direct.fetch(
      'users',
      token: AdminSession.token,
      columns: {
        'user_id',
        'auth_id',
        'name',
        'email',
        'role',
        'fcm_token',
        'created_at',
      },
      equals: {'email': email},
      limit: 1,
    );
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  static Future<List<ReportCategory>> categories() async => [
    for (final r in await AdminSession.collection(
      'admin_categories',
    ).getAll(orderBy: 'name'))
      ReportCategory.fromMap(r.data),
  ];

  static Future<List<Venue>> venues() async {
    final all = [
      for (final r in await AdminSession.collection('admin_venues').getAll())
        Venue.fromMap(r.data),
    ];
    all.sort((a, b) => a.label.compareTo(b.label));
    return all;
  }
}
