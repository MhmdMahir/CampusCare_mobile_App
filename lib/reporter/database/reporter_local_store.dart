import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/pending_operation.dart';
import 'local_database_io.dart'
    if (dart.library.js_interop) 'local_database_web.dart';
import 'local_record_codec.dart';
import 'reporter_session_store.dart';
import 'reporter_sqlite_schema.dart';

class ReporterLocalStore {
  ReporterLocalStore(this._database, this._codec);
  final Database _database;
  final LocalRecordCodec _codec;

  static Future<({ReporterLocalStore database, ReporterSessionStore sessions})>
  open(Uri project, {required bool legacy, bool directTables = false}) async {
    final namespace = sha256
        .convert(
          utf8.encode(
            directTables
                ? "${project.origin}/direct"
                : legacy
                ? project.origin
                : "${project.origin}/shared",
          ),
        )
        .toString()
        .substring(0, 24);
    const storage = FlutterSecureStorage(
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.unlocked_this_device,
      ),
    );
    final keyName = 'campuscare-$namespace-cache-key';
    var key = await storage.read(key: keyName);
    if (key == null) {
      key = base64Encode(LocalRecordCodec.randomBytes(32));
      await storage.write(key: keyName, value: key);
    }
    final database = await openReporterDatabase(namespace);
    return (
      database: ReporterLocalStore(
        database,
        LocalRecordCodec(base64Decode(key)),
      ),
      sessions: SecureReporterSessionStore(namespace, storage),
    );
  }

  ReporterLocalAccount forAccount(String owner) =>
      ReporterLocalAccount._(this, owner);

  Future<void> close() => _database.close();
}

class ReporterLocalAccount {
  ReporterLocalAccount._(this._local, String owner)
    : _queue = 'queue-$owner',
      _reports = 'reports-$owner',
      _photos = 'photos-$owner',
      _catalog = 'catalog-$owner';

  final ReporterLocalStore _local;
  final String _queue, _reports, _photos, _catalog;

  Database get _db => _local._database;
  LocalRecordCodec get _codec => _local._codec;

  String _key(String store, String id) => '$store/$id';

  static const _recordPredicate = 'store_name = ? AND record_id = ?';

  Future<void> _put(
    DatabaseExecutor client,
    String store,
    String id,
    Object value,
  ) async {
    await client.insert(reporterRecordsTable, {
      'store_name': store,
      'record_id': id,
      'ciphertext': _codec.encode(_key(store, id), value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<Map<String, Object?>>> _record(
    DatabaseExecutor client,
    String store,
    String id,
    String column,
  ) => client.query(
    reporterRecordsTable,
    columns: [column],
    where: _recordPredicate,
    whereArgs: [store, id],
  );

  Future<bool> _exists(
    DatabaseExecutor client,
    String store,
    String id,
  ) async => (await _record(client, store, id, 'record_id')).isNotEmpty;

  Future<void> _delete(DatabaseExecutor client, String store, String id) async {
    await client.delete(
      reporterRecordsTable,
      where: _recordPredicate,
      whereArgs: [store, id],
    );
  }

  Future<Object?> _get(DatabaseExecutor client, String store, String id) async {
    final records = await _record(client, store, id, 'ciphertext');
    if (records.isEmpty) return null;
    return _codec.decode(
      _key(store, id),
      records.single['ciphertext'] as String,
    );
  }

  Future<List<Map<String, dynamic>>> _rows(
    DatabaseExecutor client,
    String store,
  ) async {
    final records = await client.query(
      reporterRecordsTable,
      columns: ['record_id', 'ciphertext'],
      where: 'store_name = ?',
      whereArgs: [store],
      orderBy: 'record_id',
    );
    return [
      for (final record in records)
        _codec.decode(
              _key(store, record['record_id'] as String),
              record['ciphertext'] as String,
            )
            as Map<String, dynamic>,
    ];
  }

  Future<List<PendingOperation>> pending([DatabaseExecutor? client]) async =>
      (await _rows(
          client ?? _db,
          _queue,
        )).map(PendingOperation.fromJson).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<void> enqueue(PendingOperation operation) => _db.transaction((
    txn,
  ) async {
    if (await _exists(txn, _queue, operation.key)) return;
    await _put(txn, _queue, operation.key, operation.toJson());
    if (operation.kind == SyncOperationKind.report) {
      final draft = await _get(txn, _catalog, 'draft') as Map<String, dynamic>?;
      if (draft?['id'] == operation.reportId) {
        await _delete(txn, _catalog, 'draft');
      }
    }
  });

  Future<void> fail(PendingOperation operation, String error) =>
      _db.transaction((txn) async {
        if (!await _exists(txn, _queue, operation.key)) return;
        await _put(txn, _queue, operation.key, {
          ...operation.toJson(),
          'error': error,
        });
      });

  Future<void> discard(String key) => _delete(_db, _queue, key);

  Future<void> retry(String key) => _db.transaction((txn) async {
    final json = await _get(txn, _queue, key) as Map<String, dynamic>?;
    if (json != null) {
      json.remove('error');
      await _put(txn, _queue, key, json);
    }
  });

  Future<void> confirm(PendingOperation operation, CampusReport report) =>
      _db.transaction((txn) async {
        final id = report.draft.id;
        await _put(txn, _reports, id, report.toJson());
        if (operation.kind == SyncOperationKind.report) {
          await _put(txn, _photos, id, operation.draft.photos);
        }
        await _delete(txn, _queue, operation.key);
      });

  Future<void> replaceReports(List<CampusReport> reports) =>
      _db.transaction((txn) async {
        final ids = reports.map((report) => report.draft.id).toSet();
        final cached = await txn.query(
          reporterRecordsTable,
          columns: ['record_id'],
          where: 'store_name = ?',
          whereArgs: [_reports],
        );
        for (final record in cached) {
          final key = record['record_id'] as String;
          if (!ids.contains(key)) {
            await _delete(txn, _reports, key);
            await _delete(txn, _photos, key);
          }
        }
        for (final report in reports) {
          await _put(txn, _reports, report.draft.id, report.toJson());
        }
      });

  Future<List<CampusReport>> reports() => _db.transaction((txn) async {
    final byId = {
      for (final row in await _rows(txn, _reports))
        row['id'] as String: CampusReport.fromJson(row),
    };
    for (final operation in await pending(txn)) {
      if (operation.kind == SyncOperationKind.report) {
        byId.putIfAbsent(
          operation.reportId,
          () => CampusReport(operation.draft, [
            (
              status: ReportStatus.pending,
              date: operation.createdAt,
              note: null,
            ),
          ]),
        );
      } else if (byId[operation.reportId] case final report?
          when report.feedback == null && operation.error == null) {
        byId[operation.reportId] = CampusReport(
          report.draft,
          report.updates,
          feedback: operation.feedback,
          feedbackAt: operation.createdAt,
        );
      }
    }
    return byId.values.toList()
      ..sort((a, b) => b.updates.first.date.compareTo(a.updates.first.date));
  });

  Future<List<String>?> photos(String id) async =>
      (await _get(_db, _photos, id) as List?)?.cast<String>();

  Future<void> cachePhotos(String id, List<String> data) =>
      _put(_db, _photos, id, data);

  Future<Map<String, dynamic>?> draft() async =>
      await _get(_db, _catalog, 'draft') as Map<String, dynamic>?;

  Future<void> saveDraft(Map<String, dynamic> draft) =>
      _db.transaction((txn) async {
        final id = draft['id'] as String;
        if (await _exists(txn, _queue, 'report:$id') ||
            await _exists(txn, _reports, id)) {
          return;
        }
        await _put(txn, _catalog, 'draft', draft);
      });

  Future<Map<String, String>?> categories() async =>
      (await _get(_db, _catalog, 'categories') as Map?)?.cast<String, String>();

  Future<void> storeCategories(Map<String, String> values) =>
      _put(_db, _catalog, 'categories', values);

  Future<List<AssignedLocation>?> locations() async =>
      (await _get(_db, _catalog, 'locations') as List?)
          ?.map((row) => AssignedLocation.fromJson(row as Map<String, dynamic>))
          .toList();

  Future<void> storeLocations(List<AssignedLocation> locations) => _put(
    _db,
    _catalog,
    'locations',
    locations.map((location) => location.toJson()).toList(),
  );

  Future<List<Map<String, dynamic>>?> mapRows() async =>
      (await _get(_db, _catalog, 'maps') as List?)
          ?.cast<Map<String, dynamic>>();

  Future<void> storeMaps(List<Map<String, dynamic>> rows) =>
      _put(_db, _catalog, 'maps', rows);
}
