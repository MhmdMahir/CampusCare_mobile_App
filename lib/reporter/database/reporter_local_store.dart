import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sembast/sembast.dart';

import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/pending_operation.dart';
import 'local_database_io.dart'
    if (dart.library.js_interop) 'local_database_web.dart';
import 'local_record_codec.dart';
import 'reporter_session_store.dart';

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
    : _queue = StoreRef('queue-$owner'),
      _reports = StoreRef('reports-$owner'),
      _photos = StoreRef('photos-$owner'),
      _catalog = StoreRef('catalog-$owner');

  final ReporterLocalStore _local;
  final StoreRef<String, String> _queue, _reports, _photos, _catalog;

  Database get _db => _local._database;
  LocalRecordCodec get _codec => _local._codec;

  String _key(StoreRef<String, String> store, String id) => '${store.name}/$id';

  Future<void> _put(
    DatabaseClient client,
    StoreRef<String, String> store,
    String id,
    Object value,
  ) async {
    await store.record(id).put(client, _codec.encode(_key(store, id), value));
  }

  Future<Object?> _get(
    DatabaseClient client,
    StoreRef<String, String> store,
    String id,
  ) async {
    final value = await store.record(id).get(client);
    return value == null ? null : _codec.decode(_key(store, id), value);
  }

  Future<List<Map<String, dynamic>>> _rows(
    DatabaseClient client,
    StoreRef<String, String> store,
  ) async => (await store.find(client))
      .map(
        (row) =>
            _codec.decode(_key(store, row.key), row.value)
                as Map<String, dynamic>,
      )
      .toList();

  Future<List<PendingOperation>> pending([DatabaseClient? client]) async =>
      (await _rows(
          client ?? _db,
          _queue,
        )).map(PendingOperation.fromJson).toList()
        ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

  Future<void> enqueue(PendingOperation operation) => _db.transaction((
    txn,
  ) async {
    final record = _queue.record(operation.key);
    if (await record.exists(txn)) return;
    await _put(txn, _queue, operation.key, operation.toJson());
    if (operation.kind == SyncOperationKind.report) {
      final draft = await _get(txn, _catalog, 'draft') as Map<String, dynamic>?;
      if (draft?['id'] == operation.reportId) {
        await _catalog.record('draft').delete(txn);
      }
    }
  });

  Future<void> fail(PendingOperation operation, String error) =>
      _db.transaction((txn) async {
        if (!await _queue.record(operation.key).exists(txn)) return;
        await _put(txn, _queue, operation.key, {
          ...operation.toJson(),
          'error': error,
        });
      });

  Future<void> discard(String key) => _queue.record(key).delete(_db);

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
        await _queue.record(operation.key).delete(txn);
      });

  Future<void> replaceReports(List<CampusReport> reports) =>
      _db.transaction((txn) async {
        final ids = reports.map((report) => report.draft.id).toSet();
        for (final key in await _reports.findKeys(txn)) {
          if (!ids.contains(key)) {
            await _reports.record(key).delete(txn);
            await _photos.record(key).delete(txn);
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
        if (await _queue.record('report:$id').exists(txn) ||
            await _reports.record(id).exists(txn)) {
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
