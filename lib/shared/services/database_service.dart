import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../../admin/models/app_user.dart';
import '../../admin/models/category.dart';
import '../../admin/models/report.dart';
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
      // Bump this and add onUpgrade when the schema changes.
      version: 1,
    );
    return _instance = DatabaseService._(db);
  }

  Future<void> close() => _db.close();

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
        reject_reason TEXT
      )''');
    await db.execute('''
      CREATE TABLE tasks (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        report_id TEXT NOT NULL REFERENCES reports(id),
        assignee TEXT NOT NULL,
        due_date TEXT NOT NULL,
        priority TEXT NOT NULL,
        status TEXT NOT NULL,
        instructions TEXT,
        proof_note TEXT,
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

  Future<void> setReportStatus(
    String id,
    ReportStatus status, {
    String? rejectReason,
  }) async {
    await _db.update(
      'reports',
      {'status': status.name, 'reject_reason': rejectReason},
      where: 'id = ?',
      whereArgs: [id],
    );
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
  Future<String> nextTaskId() async {
    final rows = await _db.rawQuery('SELECT MAX(id) AS id FROM tasks');
    final last = rows.first['id'] as String?;
    final n = last == null ? 1 : int.parse(last.substring(2)) + 1;
    return 'T-${n.toString().padLeft(4, '0')}';
  }

  /// Approving a report creates its task; both happen together or not at all.
  Future<void> approveReportWithTask(Task task) async {
    await _db.transaction((txn) async {
      await txn.insert('tasks', task.toMap());
      await txn.update(
        'reports',
        {'status': ReportStatus.approved.name, 'reject_reason': null},
        where: 'id = ?',
        whereArgs: [task.reportId],
      );
    });
    _changed();
  }

  Future<void> setTaskStatus(
    String id,
    TaskStatus status, {
    String? rejectReason,
  }) async {
    await _db.update(
      'tasks',
      {'status': status.name, 'reject_reason': rejectReason},
      where: 'id = ?',
      whereArgs: [id],
    );
    _changed();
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
