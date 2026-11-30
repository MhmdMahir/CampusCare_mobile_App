import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../shared/models/app_notification.dart';
import '../../shared/models/app_user.dart';
import '../../shared/models/category.dart';
import '../../shared/models/model_utils.dart';
import '../../shared/models/report.dart';
import '../../shared/models/report_feedback.dart';
import '../../shared/models/task.dart';
import '../../shared/models/task_submission.dart';
import '../../shared/models/venue.dart';
import '../../stub/sample_data.dart';

class SqliteService {
  SqliteService._(this._db);

  final Database _db;

  static SqliteService? _instance;
  static SqliteService get instance =>
      _instance ?? (throw StateError('Call SqliteService.init() first'));

  static Future<SqliteService> init({String? path}) async {
    await _instance?._db.close();
    _instance = null;
    final db = await openDatabase(
      path ?? join(await getDatabasesPath(), 'campus_care.db'),
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, version) async {
        await _createTables(db);
        await _seed(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        for (final t in _tables.reversed) {
          await db.execute('DROP TABLE IF EXISTS $t');
        }
        await _createTables(db);
        await _seed(db);
      },
      version: 3,
    );
    return _instance = SqliteService._(db);
  }

  Future<void> close() => _db.close();

  static const _tables = [
    'users',
    'categories',
    'venues',
    'reports',
    'tasks',
    'task_submissions',
    'notifications',
    'feedback',
  ];

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        user_id TEXT PRIMARY KEY,
        auth_id TEXT UNIQUE,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        role TEXT NOT NULL CHECK (role IN ('student', 'staff', 'admin', 'maintenance')),
        fcm_token TEXT,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )''');
    await db.execute('''
      CREATE TABLE categories (
        category_id TEXT PRIMARY KEY,
        name TEXT NOT NULL UNIQUE,
        description TEXT
      )''');
    await db.execute('''
      CREATE TABLE venues (
        venue_id TEXT PRIMARY KEY,
        building TEXT NOT NULL,
        floor TEXT,
        room_code TEXT,
        latitude REAL CHECK (latitude BETWEEN -90 AND 90),
        longitude REAL CHECK (longitude BETWEEN -180 AND 180)
      )''');
    await db.execute('''
      CREATE TABLE reports (
        report_id TEXT PRIMARY KEY,
        reporter_id TEXT NOT NULL REFERENCES users(user_id),
        category_id TEXT NOT NULL REFERENCES categories(category_id),
        venue_id TEXT NOT NULL REFERENCES venues(venue_id),
        title TEXT NOT NULL,
        description TEXT,
        photo_url TEXT,
        status TEXT NOT NULL DEFAULT 'pending'
          CHECK (status IN ('pending', 'invalid', 'in_progress', 'resolved')),
        rejection_reason TEXT,
        reviewed_by TEXT REFERENCES users(user_id),
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )''');
    await db.execute('''
      CREATE TABLE tasks (
        task_id TEXT PRIMARY KEY,
        report_id TEXT NOT NULL UNIQUE REFERENCES reports(report_id),
        created_by TEXT NOT NULL REFERENCES users(user_id),
        assigned_to TEXT REFERENCES users(user_id),
        description TEXT,
        priority TEXT NOT NULL DEFAULT 'medium'
          CHECK (priority IN ('low', 'medium', 'high')),
        due_date TEXT NOT NULL,
        status TEXT NOT NULL DEFAULT 'open'
          CHECK (status IN ('open', 'assigned', 'pending_review', 'rework', 'overdue', 'completed')),
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        completed_at TEXT
      )''');
    await db.execute('''
      CREATE TABLE task_submissions (
        submission_id TEXT PRIMARY KEY,
        task_id TEXT NOT NULL REFERENCES tasks(task_id),
        submitted_by TEXT NOT NULL REFERENCES users(user_id),
        details TEXT NOT NULL,
        photo_url TEXT,
        submitted_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
        status TEXT NOT NULL DEFAULT 'pending'
          CHECK (status IN ('pending', 'approved', 'rejected')),
        rejection_reason TEXT,
        reviewed_by TEXT REFERENCES users(user_id),
        reviewed_at TEXT
      )''');
    await db.execute('''
      CREATE TABLE notifications (
        notification_id TEXT PRIMARY KEY,
        recipient_id TEXT NOT NULL REFERENCES users(user_id),
        report_id TEXT REFERENCES reports(report_id),
        type TEXT NOT NULL,
        message TEXT NOT NULL,
        is_read INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
      )''');
    await db.execute('''
      CREATE TABLE feedback (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_id TEXT NOT NULL UNIQUE REFERENCES reports(report_id),
        user_email TEXT NOT NULL,
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        comment TEXT,
        submitted_at TEXT NOT NULL
      )''');
  }

  static Future<void> _seed(Database db) async {
    final batch = db.batch();
    for (final u in seedUsers) {
      batch.insert('users', u.toMap());
    }
    for (final c in seedCategories) {
      batch.insert('categories', c.toMap());
    }
    for (final v in seedVenues) {
      batch.insert('venues', v.toMap());
    }
    for (final r in seedReports) {
      batch.insert('reports', r.toMap());
    }
    for (final t in seedTasks) {
      batch.insert('tasks', t.toMap());
    }
    for (final s in seedSubmissions) {
      batch.insert('task_submissions', s.toMap());
    }
    await batch.commit(noResult: true);
  }

  static const _venueLabel =
      "venues.building || COALESCE(' · ' || COALESCE(venues.room_code, venues.floor), '')";

  static const _reportSelect =
      '''
    SELECT reports.*, users.name AS reporter_name,
      categories.name AS category_name, $_venueLabel AS venue_label
    FROM reports
    JOIN users ON users.user_id = reports.reporter_id
    JOIN categories ON categories.category_id = reports.category_id
    JOIN venues ON venues.venue_id = reports.venue_id''';

  Future<List<Report>> reports({ReportStatus? status, int? limit}) async {
    final rows = await _db.rawQuery(
      '$_reportSelect${status == null ? '' : ' WHERE reports.status = ?'} '
      'ORDER BY reports.created_at DESC${limit == null ? '' : ' LIMIT $limit'}',
      [?status?.value],
    );
    return [for (final row in rows) Report.fromMap(row)];
  }

  Future<int> countReports({ReportStatus? status}) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM reports${status == null ? '' : ' WHERE status = ?'}',
      [?status?.value],
    );
    return rows.first['n'] as int;
  }

  Future<int> countReportsBy(String reporterId) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM reports WHERE reporter_id = ?',
      [reporterId],
    );
    return rows.first['n'] as int;
  }

  Future<Report> report(String id) async {
    final rows = await _db.rawQuery(
      '$_reportSelect WHERE reports.report_id = ?',
      [id],
    );
    return Report.fromMap(rows.first);
  }

  Future<void> submitReport(Report report) async {
    await _db.transaction((txn) async {
      await txn.insert('reports', report.toMap());
      await _notifyRole(
        txn,
        UserRole.admin,
        NotificationType.newReport,
        'New report: ${report.title}',
        reportId: report.id,
      );
    });
  }

  Future<void> rejectReport(String reportId, String reason) async {
    await _db.transaction((txn) async {
      await _setReportStatus(
        txn,
        reportId,
        ReportStatus.invalid,
        reason: reason,
      );
      await _notifyReporter(
        txn,
        reportId,
        NotificationType.reportInvalid,
        'Your report was rejected: $reason',
      );
    });
  }

  static const _taskSelect =
      '''
    SELECT tasks.*, reports.title AS report_title, $_venueLabel AS location,
      assignee.name AS assignee_name
    FROM tasks
    JOIN reports ON reports.report_id = tasks.report_id
    JOIN venues ON venues.venue_id = reports.venue_id
    LEFT JOIN users AS assignee ON assignee.user_id = tasks.assigned_to''';

  Future<List<Task>> tasks({TaskStatus? status, int? limit}) async {
    final rows = await _db.rawQuery(
      '$_taskSelect${status == null ? '' : ' WHERE tasks.status = ?'} '
      'ORDER BY tasks.created_at DESC${limit == null ? '' : ' LIMIT $limit'}',
      [?status?.value],
    );
    if (rows.isEmpty) return [];
    final ids = [for (final r in rows) r['task_id']];
    final subs = await _db.query(
      'task_submissions',
      where: 'task_id IN (${List.filled(ids.length, '?').join(',')})',
      whereArgs: ids,
    );
    final byTask = <Object?, List<TaskSubmission>>{};
    for (final s in subs) {
      byTask.putIfAbsent(s['task_id'], () => []).add(TaskSubmission.fromMap(s));
    }
    return [
      for (final row in rows) Task.fromMap(row, byTask[row['task_id']] ?? []),
    ];
  }

  Future<int> countTasks({TaskStatus? status}) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM tasks${status == null ? '' : ' WHERE status = ?'}',
      [?status?.value],
    );
    return rows.first['n'] as int;
  }

  Future<void> approveReportWithTask(Task task) async {
    final status = task.assignedTo == null
        ? TaskStatus.open
        : TaskStatus.assigned;
    await _db.transaction((txn) async {
      await txn.insert('tasks', {
        ...task.toMap(),
        'status': status.value,
        'created_at': (task.createdAt ?? DateTime.now()).toIso8601String(),
      });
      await _setReportStatus(
        txn,
        task.reportId,
        ReportStatus.inProgress,
        reviewedBy: task.createdBy,
      );
      final title = await _reportTitle(txn, task.reportId);
      await _notifyRole(
        txn,
        UserRole.maintenance,
        NotificationType.taskCreated,
        'New task: $title',
        reportId: task.reportId,
      );
      await _notifyReporter(
        txn,
        task.reportId,
        NotificationType.taskCreated,
        'Your report "$title" was approved and is being fixed.',
      );
    });
  }

  Future<void> selfAssignTask(String taskId, String staffId) async {
    await _db.update(
      'tasks',
      {'assigned_to': staffId, 'status': TaskStatus.assigned.value},
      where: 'task_id = ? AND status = ?',
      whereArgs: [taskId, TaskStatus.open.value],
    );
  }

  Future<void> submitTaskCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) async {
    await _db.transaction((txn) async {
      final task = (await txn.query(
        'tasks',
        columns: ['assigned_to', 'report_id'],
        where: 'task_id = ?',
        whereArgs: [taskId],
      )).first;
      final assignee = task['assigned_to'] as String?;
      if (assignee == null) throw StateError('Task is not assigned');
      await txn.insert(
        'task_submissions',
        TaskSubmission(
          id: newId(),
          taskId: taskId,
          submittedBy: assignee,
          details: note,
          photoUrl: photoPath,
          submittedAt: DateTime.now(),
        ).toMap(),
      );
      await txn.update(
        'tasks',
        {'status': TaskStatus.pendingReview.value},
        where: 'task_id = ?',
        whereArgs: [taskId],
      );
      await _notifyRole(
        txn,
        UserRole.admin,
        NotificationType.completionSubmitted,
        'A task is waiting for review.',
        reportId: task['report_id'] as String,
      );
    });
  }

  Future<void> approveTaskCompletion(String taskId) async {
    await _db.transaction((txn) async {
      final reportId = await _reportIdOf(txn, taskId);
      final now = DateTime.now().toIso8601String();
      await txn.update(
        'tasks',
        {'status': TaskStatus.completed.value, 'completed_at': now},
        where: 'task_id = ?',
        whereArgs: [taskId],
      );
      await txn.update(
        'task_submissions',
        {'status': SubmissionStatus.approved.name, 'reviewed_at': now},
        where: 'task_id = ? AND status = ?',
        whereArgs: [taskId, SubmissionStatus.pending.name],
      );
      await _setReportStatus(txn, reportId, ReportStatus.resolved);
      await _notifyReporter(
        txn,
        reportId,
        NotificationType.reportResolved,
        'Your report has been resolved.',
      );
    });
  }

  Future<void> rejectTaskCompletion(String taskId, String reason) async {
    await _db.transaction((txn) async {
      await txn.update(
        'tasks',
        {'status': TaskStatus.rework.value},
        where: 'task_id = ?',
        whereArgs: [taskId],
      );
      await txn.update(
        'task_submissions',
        {
          'status': SubmissionStatus.rejected.name,
          'rejection_reason': reason,
          'reviewed_at': DateTime.now().toIso8601String(),
        },
        where: 'task_id = ? AND status = ?',
        whereArgs: [taskId, SubmissionStatus.pending.name],
      );
      final task = (await txn.query(
        'tasks',
        columns: ['assigned_to', 'report_id'],
        where: 'task_id = ?',
        whereArgs: [taskId],
      )).first;
      final assignee = task['assigned_to'] as String?;
      if (assignee != null) {
        await _notify(
          txn,
          assignee,
          NotificationType.taskRework,
          'A task needs rework: $reason',
          reportId: task['report_id'] as String,
        );
      }
    });
  }

  Future<List<AppNotification>> notificationsFor(AppUser user) async {
    final rows = await _db.query(
      'notifications',
      where: 'recipient_id = ?',
      whereArgs: [user.userId],
      orderBy: 'created_at DESC',
    );
    return [for (final row in rows) AppNotification.fromMap(row)];
  }

  Future<void> markNotificationRead(String id) async {
    await _db.update(
      'notifications',
      {'is_read': 1},
      where: 'notification_id = ?',
      whereArgs: [id],
    );
  }

  Future<void> insertFeedback(ReportFeedback f) async {
    await _db.insert(
      'feedback',
      f.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<ReportFeedback?> feedbackFor(String reportId) async {
    final rows = await _db.query(
      'feedback',
      where: 'report_id = ?',
      whereArgs: [reportId],
    );
    return rows.isEmpty ? null : ReportFeedback.fromMap(rows.first);
  }

  static Future<void> _setReportStatus(
    Transaction txn,
    String id,
    ReportStatus status, {
    String? reason,
    String? reviewedBy,
  }) => txn.update(
    'reports',
    {
      'status': status.value,
      'rejection_reason': ?reason,
      'reviewed_by': ?reviewedBy,
      'updated_at': DateTime.now().toIso8601String(),
    },
    where: 'report_id = ?',
    whereArgs: [id],
  );

  static Future<String> _reportIdOf(Transaction txn, String taskId) async =>
      (await txn.query(
            'tasks',
            columns: ['report_id'],
            where: 'task_id = ?',
            whereArgs: [taskId],
          )).first['report_id']
          as String;

  static Future<String> _reportTitle(Transaction txn, String reportId) async =>
      (await txn.query(
            'reports',
            columns: ['title'],
            where: 'report_id = ?',
            whereArgs: [reportId],
          )).first['title']
          as String;

  static Future<void> _notify(
    Transaction txn,
    String recipientId,
    NotificationType type,
    String message, {
    String? reportId,
  }) => txn.insert(
    'notifications',
    AppNotification(
      id: newId(),
      recipientId: recipientId,
      reportId: reportId,
      type: type,
      message: message,
      createdAt: DateTime.now(),
    ).toMap(),
  );

  static Future<void> _notifyRole(
    Transaction txn,
    UserRole role,
    NotificationType type,
    String message, {
    String? reportId,
  }) async {
    final rows = await txn.query(
      'users',
      columns: ['user_id'],
      where: 'role = ? AND is_active = 1',
      whereArgs: [role.name],
    );
    for (final r in rows) {
      await _notify(
        txn,
        r['user_id'] as String,
        type,
        message,
        reportId: reportId,
      );
    }
  }

  static Future<void> _notifyReporter(
    Transaction txn,
    String reportId,
    NotificationType type,
    String message,
  ) async {
    final rows = await txn.query(
      'reports',
      columns: ['reporter_id'],
      where: 'report_id = ?',
      whereArgs: [reportId],
    );
    if (rows.isEmpty) return;
    await _notify(
      txn,
      rows.first['reporter_id'] as String,
      type,
      message,
      reportId: reportId,
    );
  }

  Future<List<AppUser>> users({UserRole? role}) async {
    final rows = await _db.query(
      'users',
      where: role == null ? null : 'role = ?',
      whereArgs: role == null ? null : [role.name],
      orderBy: 'user_id',
    );
    return [for (final row in rows) AppUser.fromMap(row)];
  }

  Future<AppUser?> userByEmail(String email) async {
    final rows = await _db.query(
      'users',
      where: 'email = ?',
      whereArgs: [email],
      limit: 1,
    );
    return rows.isEmpty ? null : AppUser.fromMap(rows.first);
  }

  Future<int> insertUsers(List<AppUser> users) async {
    final batch = _db.batch();
    for (final u in users) {
      batch.insert(
        'users',
        u.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    final ids = await batch.commit();
    return ids.where((id) => id != null && id != 0).length;
  }

  Future<List<ReportCategory>> categories() async {
    final rows = await _db.query('categories', orderBy: 'name');
    return [for (final row in rows) ReportCategory.fromMap(row)];
  }

  Future<void> insertCategory(ReportCategory c) async {
    await _db.insert(
      'categories',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateCategory(ReportCategory c) async {
    await _db.update(
      'categories',
      c.toMap(),
      where: 'category_id = ?',
      whereArgs: [c.id],
    );
  }

  Future<void> deleteCategory(String id) async {
    await _db.delete('categories', where: 'category_id = ?', whereArgs: [id]);
  }

  Future<List<Venue>> venues() async {
    final rows = await _db.query(
      'venues',
      orderBy: 'building, floor, room_code',
    );
    return [for (final row in rows) Venue.fromMap(row)];
  }

  Future<void> insertVenue(Venue v) async {
    await _db.insert(
      'venues',
      v.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> updateVenue(Venue v) async {
    await _db.update(
      'venues',
      v.toMap(),
      where: 'venue_id = ?',
      whereArgs: [v.id],
    );
  }

  Future<void> deleteVenue(String id) async {
    await _db.delete('venues', where: 'venue_id = ?', whereArgs: [id]);
  }
}
