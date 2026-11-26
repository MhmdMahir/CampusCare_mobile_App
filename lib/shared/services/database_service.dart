import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../admin/models/app_notification.dart';
import '../../admin/models/app_user.dart';
import '../../admin/models/category.dart';
import '../../admin/models/report.dart';
import '../../admin/models/report_feedback.dart';
import '../../admin/models/task.dart';
import '../../admin/models/venue.dart';
import '../../stub/sample_data.dart';

/// Local sqflite database. Call [init] once in main() before runApp,
/// then use [DatabaseService.instance] anywhere.
///
/// Every write bumps [changes], so screens built with `DbBuilder` reload.
class DatabaseService {
  DatabaseService._(this._db);

  final Database _db;
  final changes = ValueNotifier(0);

  static DatabaseService? _instance;
  static DatabaseService get instance =>
      _instance ?? (throw StateError('Call DatabaseService.init() first'));

  /// Opens the database (cookbook pattern: openDatabase + join + getDatabasesPath).
  /// Tests pass [path] (e.g. inMemoryDatabasePath) after setting the global
  /// `databaseFactory` from sqflite_common_ffi.
  static Future<DatabaseService> init({String? path}) async {
    await _instance?._db.close();
    _instance = null;
    final db = await openDatabase(
      // `join` from the path package builds a correct path on every platform.
      path ?? join(await getDatabasesPath(), 'campus_care.db'),
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      // Runs once, when the database file is first created.
      onCreate: (db, version) async {
        await _createTables(db);
        await _seed(db);
      },
      // v2: swimlane statuses, completion details, notifications, feedback.
      // ponytail: upgrade drops and reseeds (local dev data only); write real
      // migrations once the app holds data people care about.
      onUpgrade: (db, oldVersion, newVersion) async {
        for (final t in _tables.reversed) {
          await db.execute('DROP TABLE IF EXISTS $t');
        }
        await _createTables(db);
        await _seed(db);
      },
      version: 2,
    );
    return _instance = DatabaseService._(db);
  }

  Future<void> close() => _db.close();

  static const _tables = [
    'reports',
    'tasks',
    'users',
    'categories',
    'venues',
    'notifications',
    'feedback',
  ];

  static Future<void> _createTables(Database db) async {
    await db.execute('''
      CREATE TABLE reports (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        venue TEXT NOT NULL,
        room TEXT,
        category TEXT NOT NULL,
        reported_by TEXT NOT NULL,
        submitted_at TEXT NOT NULL,
        status TEXT NOT NULL,
        description TEXT NOT NULL,
        photo_path TEXT,
        reject_reason TEXT
      )''');
    await db.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        report_id TEXT NOT NULL REFERENCES reports(id),
        assignee TEXT,
        due_date TEXT NOT NULL,
        priority TEXT NOT NULL,
        status TEXT NOT NULL,
        instructions TEXT,
        completion_note TEXT,
        completion_photo_path TEXT,
        submitted_at TEXT,
        reject_reason TEXT
      )''');
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        role TEXT NOT NULL,
        campus_id TEXT,
        faculty TEXT,
        department TEXT,
        joined_at TEXT
      )''');
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE venues (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE,
        description TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE notifications (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        recipient_email TEXT,
        recipient_role TEXT,
        message TEXT NOT NULL,
        report_id TEXT REFERENCES reports(id),
        task_id TEXT REFERENCES tasks(id),
        created_at TEXT NOT NULL,
        read INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE feedback (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        report_id TEXT NOT NULL UNIQUE REFERENCES reports(id),
        user_email TEXT NOT NULL,
        rating INTEGER NOT NULL CHECK (rating BETWEEN 1 AND 5),
        comment TEXT,
        submitted_at TEXT NOT NULL
      )''');
  }

  static Future<void> _seed(Database db) async {
    final batch = db.batch();
    for (final r in seedReports) {
      batch.insert('reports', r.toMap());
    }
    for (final t in seedTasks) {
      batch.insert('tasks', t.toMap());
    }
    for (final u in seedUsers) {
      batch.insert('users', u.toMap());
    }
    for (final c in seedCategories) {
      batch.insert('categories', c.toMap());
    }
    for (final v in seedVenues) {
      batch.insert('venues', v.toMap());
    }
    await batch.commit(noResult: true);
  }

  void _changed() => changes.value++;

  // ---- Reports ----

  Future<List<Report>> reports({ReportStatus? status, int? limit}) async {
    final rows = await _db.query(
      'reports',
      where: status == null ? null : 'status = ?',
      whereArgs: status == null ? null : [status.name],
      orderBy: 'submitted_at DESC',
      limit: limit,
    );
    return [for (final row in rows) Report.fromMap(row)];
  }

  Future<int> countReports({ReportStatus? status}) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM reports${status == null ? '' : ' WHERE status = ?'}',
      [?status?.name],
    );
    return rows.first['n'] as int;
  }

  Future<int> countReportsBy(String reporterName) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM reports WHERE reported_by = ?',
      [reporterName],
    );
    return rows.first['n'] as int;
  }

  Future<Report> report(String id) async {
    final rows = await _db.query('reports', where: 'id = ?', whereArgs: [id]);
    return Report.fromMap(rows.first);
  }

  /// Next id after the highest existing one, e.g. R-0143.
  Future<String> nextReportId() => _nextId('reports', 'R');

  // Swimlane, Student/Staff lane: "Create & submit report".
  // System: report → pending, notify admin.
  Future<void> submitReport(Report report) async {
    await _db.transaction((txn) async {
      await txn.insert('reports', report.toMap());
      await _notify(
        txn,
        AppNotification(
          type: NotificationType.newReport,
          recipientRole: UserRole.admin,
          message: 'New report ${report.id}: ${report.title}',
          reportId: report.id,
          createdAt: DateTime.now(),
        ),
      );
    });
    _changed();
  }

  // Admin lane: "Reject report" (fill reason).
  // System: report → invalid, notify student.
  Future<void> rejectReport(String reportId, String reason) async {
    await _db.transaction((txn) async {
      await txn.update(
        'reports',
        {'status': ReportStatus.invalid.name, 'reject_reason': reason},
        where: 'id = ?',
        whereArgs: [reportId],
      );
      await _notifyReporter(
        txn,
        reportId,
        NotificationType.reportInvalid,
        'Your report $reportId was rejected: $reason',
      );
    });
    _changed();
  }

  // ---- Tasks ----

  static const _taskSelect = '''
    SELECT tasks.*, reports.title AS report_title,
      reports.venue || COALESCE(' · ' || reports.room, '') AS location
    FROM tasks JOIN reports ON reports.id = tasks.report_id''';

  Future<List<Task>> tasks({TaskStatus? status, int? limit}) async {
    final rows = await _db.rawQuery(
      '$_taskSelect${status == null ? '' : ' WHERE tasks.status = ?'} '
      'ORDER BY tasks.id DESC${limit == null ? '' : ' LIMIT $limit'}',
      [?status?.name],
    );
    return [for (final row in rows) Task.fromMap(row)];
  }

  Future<int> countTasks({TaskStatus? status}) async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS n FROM tasks${status == null ? '' : ' WHERE status = ?'}',
      [?status?.name],
    );
    return rows.first['n'] as int;
  }

  /// Next id after the highest existing one, e.g. T-0088.
  Future<String> nextTaskId() => _nextId('tasks', 'T');

  // Admin lane: "Approve report? → Yes → Create task".
  // System: task → open (in progress if the admin already picked someone),
  // report → in progress, notify maintenance & student.
  Future<void> approveReportWithTask(Task task) async {
    final status = task.assignee == null
        ? TaskStatus.open
        : TaskStatus.inProgress;
    await _db.transaction((txn) async {
      await txn.insert('tasks', {...task.toMap(), 'status': status.name});
      await _setReportStatus(txn, task.reportId, ReportStatus.inProgress);
      await _notify(
        txn,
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
        txn,
        task.reportId,
        NotificationType.taskCreated,
        'Your report ${task.reportId} was approved and is being fixed.',
        taskId: task.id,
      );
    });
    _changed();
  }

  // Maintenance lane: "Self-assign to task". Task → in progress.
  Future<void> selfAssignTask(String taskId, String staffName) async {
    await _db.update(
      'tasks',
      {'assignee': staffName, 'status': TaskStatus.inProgress.name},
      where: 'id = ? AND status = ?',
      whereArgs: [taskId, TaskStatus.open.name],
    );
    _changed();
  }

  // Maintenance lane: "Do work & submit completion" (also the redo after rework).
  // System: task → pending review, notify admin.
  Future<void> submitTaskCompletion(
    String taskId, {
    required String note,
    String? photoPath,
  }) async {
    await _db.transaction((txn) async {
      await txn.update(
        'tasks',
        {
          'status': TaskStatus.pendingReview.name,
          'completion_note': note,
          'completion_photo_path': photoPath,
          'submitted_at': DateTime.now().toIso8601String(),
          'reject_reason': null,
        },
        where: 'id = ?',
        whereArgs: [taskId],
      );
      await _notify(
        txn,
        AppNotification(
          type: NotificationType.completionSubmitted,
          recipientRole: UserRole.admin,
          message: 'Task $taskId is waiting for review.',
          taskId: taskId,
          createdAt: DateTime.now(),
        ),
      );
    });
    _changed();
  }

  // Admin lane: "Approve completion? → Yes".
  // System: task → completed, report → resolved, notify student.
  Future<void> approveTaskCompletion(String taskId) async {
    await _db.transaction((txn) async {
      final reportId = await _reportIdOf(txn, taskId);
      await txn.update(
        'tasks',
        {'status': TaskStatus.completed.name},
        where: 'id = ?',
        whereArgs: [taskId],
      );
      await _setReportStatus(txn, reportId, ReportStatus.resolved);
      await _notifyReporter(
        txn,
        reportId,
        NotificationType.reportResolved,
        'Your report $reportId has been resolved.',
        taskId: taskId,
      );
    });
    _changed();
  }

  // Admin lane: "Approve completion? → No → Reject completion" (fill reason).
  // System: task → rework, notify maintenance.
  Future<void> rejectTaskCompletion(String taskId, String reason) async {
    await _db.transaction((txn) async {
      await txn.update(
        'tasks',
        {'status': TaskStatus.rework.name, 'reject_reason': reason},
        where: 'id = ?',
        whereArgs: [taskId],
      );
      final assignee =
          (await txn.query(
                'tasks',
                columns: ['assignee'],
                where: 'id = ?',
                whereArgs: [taskId],
              )).first['assignee']
              as String?;
      await _notify(
        txn,
        AppNotification(
          type: NotificationType.taskRework,
          recipientEmail: assignee == null
              ? null
              : await _emailOf(txn, assignee),
          recipientRole: UserRole.maintenance,
          message: 'Task $taskId needs rework: $reason',
          taskId: taskId,
          createdAt: DateTime.now(),
        ),
      );
    });
    _changed();
  }

  // ---- Notifications ----

  /// Notifications for [user]: sent to their email or to their role.
  Future<List<AppNotification>> notificationsFor(AppUser user) async {
    final rows = await _db.query(
      'notifications',
      where:
          'recipient_email = ? OR (recipient_email IS NULL AND recipient_role = ?)',
      whereArgs: [user.email, user.role.name],
      orderBy: 'created_at DESC',
    );
    return [for (final row in rows) AppNotification.fromMap(row)];
  }

  Future<void> markNotificationRead(int id) async {
    await _db.update(
      'notifications',
      {'read': 1},
      where: 'id = ?',
      whereArgs: [id],
    );
    _changed();
  }

  // ---- Feedback ----

  // Student/Staff lane: "Give feedback" (optional, after the report is resolved).
  Future<void> insertFeedback(ReportFeedback f) async {
    await _db.insert(
      'feedback',
      f.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _changed();
  }

  Future<ReportFeedback?> feedbackFor(String reportId) async {
    final rows = await _db.query(
      'feedback',
      where: 'report_id = ?',
      whereArgs: [reportId],
    );
    return rows.isEmpty ? null : ReportFeedback.fromMap(rows.first);
  }

  // ---- Workflow helpers ----

  Future<String> _nextId(String table, String prefix) async {
    final rows = await _db.rawQuery('SELECT MAX(id) AS id FROM $table');
    final last = rows.first['id'] as String?;
    final n = last == null ? 1 : int.parse(last.substring(2)) + 1;
    return '$prefix-${n.toString().padLeft(4, '0')}';
  }

  static Future<void> _setReportStatus(
    Transaction txn,
    String id,
    ReportStatus status,
  ) => txn.update(
    'reports',
    {'status': status.name},
    where: 'id = ?',
    whereArgs: [id],
  );

  static Future<String> _reportIdOf(Transaction txn, String taskId) async =>
      (await txn.query(
            'tasks',
            columns: ['report_id'],
            where: 'id = ?',
            whereArgs: [taskId],
          )).first['report_id']
          as String;

  static Future<String?> _emailOf(Transaction txn, String name) async {
    final rows = await txn.query(
      'users',
      columns: ['email'],
      where: 'name = ?',
      whereArgs: [name],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['email'] as String;
  }

  static Future<void> _notify(Transaction txn, AppNotification n) =>
      txn.insert('notifications', n.toMap());

  /// Reports store the reporter's name; look up their email to notify them.
  static Future<void> _notifyReporter(
    Transaction txn,
    String reportId,
    NotificationType type,
    String message, {
    String? taskId,
  }) async {
    final rows = await txn.rawQuery(
      'SELECT users.email FROM reports JOIN users ON users.name = reports.reported_by '
      'WHERE reports.id = ?',
      [reportId],
    );
    if (rows.isEmpty) return; // reporter has no account in this database
    await _notify(
      txn,
      AppNotification(
        type: type,
        recipientEmail: rows.first['email'] as String,
        message: message,
        reportId: reportId,
        taskId: taskId,
        createdAt: DateTime.now(),
      ),
    );
  }

  // ---- Users ----

  Future<List<AppUser>> users({UserRole? role}) async {
    final rows = await _db.query(
      'users',
      where: role == null ? null : 'role = ?',
      whereArgs: role == null ? null : [role.name],
      orderBy: 'id',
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

  /// Bulk insert (CSV import). Skips users whose email already exists.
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
    _changed();
    return ids.where((id) => id != null && id != 0).length;
  }

  // ---- Categories ----

  Future<List<ReportCategory>> categories() async {
    final rows = await _db.query('categories', orderBy: 'id');
    return [for (final row in rows) ReportCategory.fromMap(row)];
  }

  /// [c.id] is null for a new category; SQLite assigns it.
  Future<void> insertCategory(ReportCategory c) async {
    await _db.insert(
      'categories',
      c.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _changed();
  }

  Future<void> updateCategory(ReportCategory c) async {
    await _db.update(
      'categories',
      c.toMap(),
      // Pass the id as a whereArg to prevent SQL injection.
      where: 'id = ?',
      whereArgs: [c.id],
    );
    _changed();
  }

  Future<void> deleteCategory(int id) async {
    await _db.delete('categories', where: 'id = ?', whereArgs: [id]);
    _changed();
  }

  // ---- Venues ----

  Future<List<Venue>> venues() async {
    final rows = await _db.query('venues', orderBy: 'id');
    return [for (final row in rows) Venue.fromMap(row)];
  }

  /// [v.id] is null for a new venue; SQLite assigns it.
  Future<void> insertVenue(Venue v) async {
    await _db.insert(
      'venues',
      v.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    _changed();
  }

  Future<void> updateVenue(Venue v) async {
    await _db.update('venues', v.toMap(), where: 'id = ?', whereArgs: [v.id]);
    _changed();
  }

  Future<void> deleteVenue(int id) async {
    await _db.delete('venues', where: 'id = ?', whereArgs: [id]);
    _changed();
  }
}
