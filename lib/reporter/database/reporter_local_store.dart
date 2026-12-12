import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:uuid/uuid.dart';

import '../../shared/data_management/offline_first.dart';
import '../../shared/data_management/local_record_codec.dart';
import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/pending_operation.dart';

class ReporterLocalStore {
  ReporterLocalStore(Database database, LocalRecordCodec codec)
    : shared = LocalDatabase(database, codec);

  ReporterLocalStore.shared(this.shared);

  final LocalDatabase shared;

  static const reportSchema = OfflineSchema(
    'reporter_reports',
    columns: {
      'category',
      'category_id',
      'location_id',
      'venue',
      'title',
      'details',
      'latitude',
      'longitude',
      'status',
      'created_at',
      'report_updates',
      'report_feedback',
      'photo_url',
      'photos',
    },
    requiredColumns: {
      'category',
      'venue',
      'title',
      'details',
      'report_updates',
    },
  );

  static const photoSchema = OfflineSchema(
    'reporter_photos',
    columns: {'report_id', 'photos'},
    requiredColumns: {'report_id', 'photos'},
    references: [
      OfflineReference('report_id', 'reporter_reports', cascade: true),
    ],
  );

  static String namespace(
    Uri project, {
    required bool legacy,
    bool directTables = false,
  }) => sha256
      .convert(
        utf8.encode(
          directTables
              ? '${project.origin}/direct'
              : legacy
              ? project.origin
              : '${project.origin}/shared',
        ),
      )
      .toString()
      .substring(0, 24);

  ReporterLocalAccount forAccount(String owner) =>
      ReporterLocalAccount._(shared, owner);
}

class ReporterLocalAccount {
  ReporterLocalAccount._(this._db, this.owner);

  static const _reports = 'reporter_reports';
  static const _photos = 'reporter_photos';
  final LocalDatabase _db;
  final String owner;
  String get _catalog => 'catalog-$owner';
  String get _legacyQueue => 'queue-$owner';

  Future<void> migrate() => _db.transaction((txn) async {
    for (final row in await _db.legacyRows(txn, 'reports-$owner')) {
      final data = row.value as OfflineData;
      await _putReport(txn, CampusReport.fromJson(data));
      await _db.deleteLegacy(txn, 'reports-$owner', row.id);
    }
    for (final row in await _db.legacyRows(txn, 'photos-$owner')) {
      if (await _cached(txn, row.id) == null) continue;
      await _savePhotos(txn, row.id, (row.value as List).cast<String>());
      await _db.deleteLegacy(txn, 'photos-$owner', row.id);
    }
    final oldQueue = await _db.legacyRows(txn, _legacyQueue);
    final operations =
        oldQueue
            .map((row) => PendingOperation.fromJson(row.value as OfflineData))
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    for (final operation in operations) {
      await _enqueue(txn, operation);
      await _db.deleteLegacy(txn, _legacyQueue, operation.key);
    }
  });

  static PendingOperation fromQueue(QueuedWrite op) => PendingOperation(
    kind: SyncOperationKind.values.byName(op.kind),
    reportId: op.record,
    createdAt: op.createdAt,
    payload: op.payload,
    error: op.error,
  );

  Future<List<QueuedWrite>> _queue({Transaction? txn, String? report}) =>
      _db.getPendingOperations(
        owner,
        table: _reports,
        record: report,
        inTransaction: txn,
      );

  Future<OfflineRecord?> _cached(Transaction txn, String id) =>
      _db.getById(owner, _reports, id, inTransaction: txn);

  Future<void> enqueue(PendingOperation operation) =>
      _db.transaction((txn) => _enqueue(txn, operation));

  Future<void> _enqueue(Transaction txn, PendingOperation operation) async {
    final id = operation.reportId;
    final queue = await _queue(txn: txn, report: id);
    if (queue.any((op) => op.slot == operation.key)) return;
    final current = await _cached(txn, id);
    if (operation.kind == SyncOperationKind.report) {
      if (current == null) {
        await _putReport(
          txn,
          CampusReport(operation.draft, [
            (
              status: ReportStatus.pending,
              date: operation.createdAt,
              note: null,
            ),
          ]),
          fromServer: false,
          state: operation.error == null
              ? OfflineState.pendingCreate
              : OfflineState.failed,
        );
      }
      final draft =
          await _db.readLegacy(_catalog, 'draft', inTransaction: txn)
              as OfflineData?;
      if (draft?['id'] == id) await _db.deleteLegacy(txn, _catalog, 'draft');
    } else if (current != null) {
      await _state(
        txn,
        current,
        operation.error == null
            ? OfflineState.pendingUpdate
            : OfflineState.failed,
      );
    }
    await _db.enqueueOperation(
      txn,
      QueuedWrite(
        id: const Uuid().v4(),
        account: owner,
        table: _reports,
        record: id,
        kind: operation.kind.name,
        slot: operation.key,
        payload: operation.payload,
        createdAt: operation.createdAt,
        error: operation.error,
      ),
    );
  }

  Future<void> fail(
    Transaction txn,
    QueuedWrite op,
    SyncFailure failure,
  ) async {
    final row = await _cached(txn, op.record);
    if (row != null) {
      await _state(
        txn,
        row,
        failure.kind == SyncFailureKind.conflict
            ? OfflineState.conflict
            : OfflineState.failed,
      );
    }
  }

  Future<void> discard(String key) => _db.transaction((txn) async {
    final operation = (await _queue(
      txn: txn,
    )).where((op) => op.slot == key && op.error != null).firstOrNull;
    if (operation == null) return;
    await _db.markOperationSynced(txn, operation);
    final row = await _cached(txn, operation.record);
    if (row == null) return;
    if (row.lastSyncedAt == null &&
        operation.kind == SyncOperationKind.report.name) {
      await _db.delete(txn, owner, _reports, row.id);
    } else {
      await _state(txn, row, OfflineState.synced);
    }
  });

  Future<void> retry(String key) => _db.transaction((txn) async {
    final op = (await _queue(
      txn: txn,
    )).where((op) => op.slot == key && op.error != null).firstOrNull;
    if (op == null) return;
    await _db.retryOperation(txn, op);
    final row = await _cached(txn, op.record);
    if (row != null) {
      await _state(
        txn,
        row,
        op.kind == SyncOperationKind.report.name
            ? OfflineState.pendingCreate
            : OfflineState.pendingUpdate,
      );
    }
  });

  Future<void> confirm(
    Transaction txn,
    QueuedWrite op,
    CampusReport report,
  ) async {
    final id = report.draft.id;
    final newer = (await _queue(
      txn: txn,
      report: id,
    )).where((item) => item.id != op.id).firstOrNull;
    await _putReport(
      txn,
      report,
      state: newer == null ? OfflineState.synced : OfflineState.pendingUpdate,
    );
    if (op.kind == SyncOperationKind.report.name) {
      await _savePhotos(txn, id, fromQueue(op).draft.photos);
    }
  }

  Future<void> _putReport(
    Transaction txn,
    CampusReport report, {
    OfflineState state = OfflineState.synced,
    bool fromServer = true,
  }) {
    final now = DateTime.now().toUtc();
    return _db.put(
      txn,
      owner,
      _reports,
      OfflineRecord(
        id: report.draft.id,
        data: report.toJson(),
        state: state,
        updatedAt: now,
        lastSyncedAt: fromServer ? now : null,
      ),
    );
  }

  Future<void> _state(Transaction txn, OfflineRecord row, OfflineState state) =>
      _db.put(
        txn,
        owner,
        _reports,
        OfflineRecord(
          id: row.id,
          data: row.data,
          updatedAt: row.updatedAt,
          lastSyncedAt: row.lastSyncedAt,
          state: state,
        ),
      );

  Future<void> replaceReports(List<CampusReport> reports) =>
      _db.transaction((txn) async {
        final ids = reports.map((report) => report.draft.id).toSet();
        final queue = await _queue(txn: txn);
        final pending = {for (final op in queue) op.record: op};
        final cached = await _db.getAll(owner, _reports, inTransaction: txn);
        for (final row in cached) {
          if (ids.contains(row.id)) continue;
          final op = pending[row.id];
          if (op?.kind == SyncOperationKind.report.name &&
              row.lastSyncedAt == null) {
            continue;
          }
          await _db.delete(txn, owner, _reports, row.id);
        }
        for (final report in reports) {
          final operation = pending[report.draft.id];
          await _putReport(
            txn,
            report,
            state: switch (operation) {
              null => OfflineState.synced,
              QueuedWrite(error: String()) => OfflineState.failed,
              _ => OfflineState.pendingUpdate,
            },
          );
        }
      });

  Future<List<CampusReport>> reports() => _db.transaction((txn) async {
    final byId = {
      for (final row in await _db.getAll(owner, _reports, inTransaction: txn))
        row.id: CampusReport.fromJson(row.data),
    };
    for (final change in await _queue(txn: txn)) {
      if (change.kind != SyncOperationKind.feedback.name ||
          change.error != null) {
        continue;
      }
      final report = byId[change.record];
      if (report == null || report.feedback != null) continue;
      byId[change.record] = CampusReport(
        report.draft,
        report.updates,
        feedback: fromQueue(change).feedback,
        feedbackAt: change.createdAt,
      );
    }
    return byId.values.toList()
      ..sort((a, b) => b.updates.first.date.compareTo(a.updates.first.date));
  });

  Future<List<String>?> photos(String id) async =>
      ((await _db.getById(owner, _photos, id))?.data['photos'] as List?)
          ?.cast<String>();

  Future<void> cachePhotos(String id, List<String> data) =>
      _db.transaction((txn) async {
        if (await _cached(txn, id) != null) await _savePhotos(txn, id, data);
      });

  Future<void> _savePhotos(Transaction txn, String id, List<String> data) =>
      _db.put(
        txn,
        owner,
        _photos,
        OfflineRecord(
          id: id,
          data: {'id': id, 'report_id': id, 'photos': data},
          state: OfflineState.synced,
          updatedAt: DateTime.now().toUtc(),
        ),
      );

  Future<OfflineData?> draft() async =>
      await _db.readLegacy(_catalog, 'draft') as OfflineData?;

  Future<void> saveDraft(OfflineData draft) => _db.transaction((txn) async {
    final id = draft['id'] as String;
    if (await _cached(txn, id) != null ||
        (await _queue(
          txn: txn,
          report: id,
        )).any((op) => op.kind == SyncOperationKind.report.name)) {
      return;
    }
    await _db.putLegacy(txn, _catalog, 'draft', draft);
  });

  Future<Map<String, String>?> categories() async =>
      (await _db.readLegacy(_catalog, 'categories') as Map?)
          ?.cast<String, String>();

  Future<void> storeCategories(Map<String, String> values) =>
      _save('categories', values);

  Future<List<AssignedLocation>?> locations() async =>
      (await _db.readLegacy(_catalog, 'locations') as List?)
          ?.map((row) => AssignedLocation.fromJson(row as OfflineData))
          .toList();

  Future<void> storeLocations(List<AssignedLocation> values) =>
      _save('locations', values.map((location) => location.toJson()).toList());

  Future<List<OfflineData>?> mapRows() async =>
      (await _db.readLegacy(_catalog, 'maps') as List?)?.cast<OfflineData>();

  Future<void> storeMaps(List<OfflineData> rows) => _save('maps', rows);

  Future<void> _save(String id, Object value) =>
      _db.transaction((txn) => _db.putLegacy(txn, _catalog, id, value));
}
