import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:uuid/uuid.dart';

import 'local_database.dart';
import 'remote_database.dart';
import 'sync_manager.dart';

const _ids = Uuid();

/// Configuration for a PostgREST collection. Use a SyncJob for custom
/// workflows that combine RPC, storage or more than one server table.
class OfflineTable {
  const OfflineTable(
    this.schema, {
    this.remoteTable,
    this.ownerColumn,
    this.versionColumn,
    this.mutationIdColumn,
    this.writableColumns = const {},
    this.writes = const {},
    this.createId,
    this.validate,
    this.decode,
    this.encode,
  });

  final OfflineSchema schema;
  final String? remoteTable, ownerColumn, versionColumn, mutationIdColumn;
  final Set<String> writableColumns;
  final Set<OfflineWrite> writes;
  final Object Function()? createId;
  final void Function(OfflineData data)? validate;
  final OfflineData Function(OfflineData remote)? decode;
  final OfflineData Function(OfflineData changes)? encode;
}

class OfflineRepository {
  OfflineRepository(this.table, this._local, this._remote, this._sync) {
    final config = table;
    checkedIdentifier(_remoteName);
    config.schema.checkColumns([
      ...config.writableColumns,
      ?config.ownerColumn,
      ?config.versionColumn,
      ?config.mutationIdColumn,
    ]);
    if (config.writableColumns.intersection({
      _primary,
      ?config.ownerColumn,
      ?config.versionColumn,
      ?config.mutationIdColumn,
    }).isNotEmpty) {
      throw ArgumentError(
        'Key, owner, version and mutation columns are managed by the repository.',
      );
    }
    if (config.versionColumn == null &&
        config.writes.any((kind) => kind != OfflineWrite.create)) {
      throw ArgumentError(
        'Updates and deletes require a server version column.',
      );
    }
  }

  final OfflineTable table;
  final LocalDatabase _local;
  final RemoteDatabase _remote;
  final SyncManager _sync;
  final _readRefresh = <(int, String), DateTime>{};

  String get _name => table.schema.name;
  String get _remoteName => table.remoteTable ?? _name;
  String get _primary => table.schema.primaryKey;
  Set<String> get _columns => {_primary, ...table.schema.columns};

  ValueListenable<SyncStatus> get status => _sync.status;

  (String, int) _account() {
    final account = _sync.account;
    if (account == null) {
      throw const SyncFailure(
        SyncFailureKind.expired,
        'Sign in to use this collection.',
      );
    }
    return (account, _sync.generation);
  }

  void _check(int generation) {
    if (!_sync.isCurrent(generation)) {
      throw const SyncFailure(
        SyncFailureKind.expired,
        'The active account changed.',
      );
    }
  }

  void _refreshAfterRead(String account, int generation) {
    if (!_sync.online) return;
    final key = (generation, account);
    final last = _readRefresh[key];
    final now = DateTime.now();
    if (last == null || now.difference(last) >= _sync.interval) {
      _readRefresh
        ..clear()
        ..[key] = now;
      _sync.changed();
    }
  }

  /// Read the current cache immediately, then request a background refresh.
  Future<List<OfflineRecord>> getAll({
    Map<String, Object?> equals = const {},
    String? orderBy,
    bool descending = false,
    int? limit,
    int offset = 0,
  }) async {
    table.schema.checkColumns([...equals.keys, ?orderBy]);
    if (offset < 0 || (limit != null && limit < 1)) {
      throw ArgumentError('Invalid page.');
    }
    final (account, generation) = _account();
    final useSqlPage =
        equals.isEmpty &&
        orderBy == null &&
        !descending &&
        (offset == 0 || limit != null);
    final rows = await _local.getAll(
      account,
      _name,
      limit: useSqlPage ? limit : null,
      offset: useSqlPage && offset != 0 ? offset : null,
    );
    _check(generation);
    _refreshAfterRead(account, generation);
    if (useSqlPage) return rows;
    final matches = rows
        .where(
          (row) => equals.entries.every(
            (entry) => row.data[entry.key] == entry.value,
          ),
        )
        .toList();
    final key = orderBy ?? _primary;
    matches.sort((a, b) {
      final left = a.data[key];
      final right = b.data[key];
      final comparison = left is num && right is num
          ? left.compareTo(right)
          : (left?.toString() ?? '').compareTo(right?.toString() ?? '');
      return comparison == 0
          ? a.id.compareTo(b.id)
          : (descending ? -comparison : comparison);
    });
    return (limit == null
            ? matches.skip(offset)
            : matches.skip(offset).take(limit))
        .toList();
  }

  Future<OfflineRecord?> getById(Object id) async {
    final (account, generation) = _account();
    final value = await _local.getById(account, _name, id.toString());
    _check(generation);
    _refreshAfterRead(account, generation);
    return value?.deleted == true ? null : value;
  }

  Future<bool> get hasSynced async {
    final (account, generation) = _account();
    final metadata = await _local.readSync(account, _name);
    _check(generation);
    return metadata != null;
  }

  Future<OfflineRecord> create(OfflineData data) => _write(
    OfflineWrite.create,
    data[table.schema.primaryKey] ?? table.createId?.call() ?? _ids.v4(),
    data,
  );

  Future<OfflineRecord> update(Object id, OfflineData changes) =>
      _write(OfflineWrite.update, id, changes);

  Future<OfflineRecord> delete(Object id) =>
      _write(OfflineWrite.delete, id, const {});

  Future<OfflineRecord> _write(
    OfflineWrite kind,
    Object key,
    OfflineData changes,
  ) async {
    if (!table.writes.contains(kind)) {
      throw const SyncFailure(
        SyncFailureKind.rejected,
        'This change is unavailable for this collection.',
      );
    }
    if ((key is! String && key is! int) || key.toString().isEmpty) {
      throw ArgumentError('Invalid row ID.');
    }
    final changedFields = {...changes};
    if (kind == OfflineWrite.create) changedFields.remove(_primary);
    if (!table.writableColumns.containsAll(changedFields.keys)) {
      throw ArgumentError(
        'The change contains a field that is read-only or unavailable.',
      );
    }
    if (kind == OfflineWrite.update && changedFields.isEmpty) {
      throw ArgumentError('No changes supplied.');
    }
    final id = key.toString();
    final (account, generation) = _account();
    final result = await _local.transaction((txn) async {
      _check(generation);
      final existing = await _local.getById(
        account,
        _name,
        id,
        inTransaction: txn,
      );
      final current = await _local.getPendingOperations(
        account,
        table: _name,
        record: id,
        inTransaction: txn,
      );
      if (kind == OfflineWrite.create
          ? existing != null || current.isNotEmpty
          : existing == null || existing.deleted) {
        throw const SyncFailure(
          SyncFailureKind.conflict,
          'This record is unavailable for the requested change.',
        );
      }
      if (current.any((op) => op.error != null)) {
        throw const SyncFailure(
          SyncFailureKind.conflict,
          'Resolve the pending change before editing again.',
        );
      }
      final data = {
        ...table.schema.defaults,
        ...?existing?.data,
        ...changedFields,
        _primary: key,
        ?table.ownerColumn: account,
      };
      if (kind != OfflineWrite.delete) {
        table.validate?.call(data);
        for (final ref in table.schema.references) {
          final parentId = data[ref.column]?.toString();
          if (parentId == null) continue;
          if (ref.target == _name && parentId == id) continue;
          final parent = await _local.getById(
            account,
            ref.target,
            parentId,
            inTransaction: txn,
          );
          if (parent == null || parent.deleted) {
            throw const SyncFailure(
              SyncFailureKind.rejected,
              'The related record is unavailable.',
            );
          }
        }
      }
      final timestamp = DateTime.now().toUtc();
      final record = OfflineRecord(
        id: id,
        data: data,
        state: _pendingState(kind),
        updatedAt: timestamp,
        lastSyncedAt: existing?.lastSyncedAt,
        version: existing?.version,
        deleted: kind == OfflineWrite.delete,
      );
      final payload = {
        _primary: key,
        if (kind == OfflineWrite.create)
          for (final entry in table.schema.defaults.entries)
            if (table.writableColumns.contains(entry.key))
              entry.key: entry.value,
        ...changedFields,
      };
      await _local.put(txn, account, _name, record);
      await _local.enqueueOperation(
        txn,
        QueuedWrite(
          id: _ids.v4(),
          account: account,
          table: _name,
          record: id,
          kind: kind.name,
          payload: payload,
          createdAt: timestamp,
          baseVersion: existing?.version,
        ),
      );
      _check(generation);
      return record;
    });
    _check(generation);
    _sync.changed();
    return result;
  }

  /// Retry a rejected operation with its original concurrency guard.
  Future<void> retry(String operationId) async {
    final (account, generation) = _account();
    await _local.transaction((txn) async {
      _check(generation);
      final ops = await _local.getPendingOperations(
        account,
        table: _name,
        inTransaction: txn,
      );
      final op = ops
          .where(
            (op) => op.id == operationId && op.error != null && !op.conflict,
          )
          .firstOrNull;
      if (op == null) return;
      await _local.retryOperation(txn, op);
      final row = await _local.getById(
        account,
        _name,
        op.record,
        inTransaction: txn,
      );
      if (row != null) {
        await _local.put(
          txn,
          account,
          _name,
          OfflineRecord(
            id: row.id,
            data: row.data,
            state: _pendingState(OfflineWrite.values.byName(op.kind)),
            lastSyncedAt: row.lastSyncedAt,
            version: row.version,
            updatedAt: row.updatedAt,
            deleted: row.deleted,
          ),
        );
      }
    });
    _sync.changed();
  }

  /// Explicitly discard rejected or conflicting edits and reload the server row.
  Future<void> keepServer(Object id) async {
    final (account, generation) = _account();
    await _local.transaction((txn) async {
      _check(generation);
      final includes = await _local.getPendingOperations(
        account,
        table: _name,
        record: id.toString(),
        inTransaction: txn,
      );
      if (includes.isEmpty || includes.first.error == null) return;
      for (final op in includes) {
        await _local.markOperationSynced(txn, op);
      }
      await _local.delete(txn, account, _name, id.toString());
    });
    _sync.changed();
  }

  SyncJob get job =>
      SyncJob(_name, push: _push, stagePull: _pull, onFailure: _markFailed);

  Map<String, Object> _scope(String account) => {?table.ownerColumn: account};

  Future<OfflineData?> _remoteRow(SyncContext context, Object key) async =>
      (await _remote.fetch(
        _remoteName,
        token: context.token,
        columns: _columns,
        equals: {..._scope(context.account), _primary: key},
        limit: 1,
      )).firstOrNull;

  Future<Future<void> Function(Transaction)> _push(
    SyncContext context,
    QueuedWrite op,
  ) async {
    final kind = OfflineWrite.values.byName(op.kind);
    final key = op.payload[_primary] as Object;
    final filters = {..._scope(op.account), _primary: key};
    final payload = Map<String, dynamic>.of(op.payload)..remove(_primary);
    final changes = table.encode?.call(payload) ?? payload;
    if (!table.writableColumns.containsAll(changes.keys)) {
      throw const SyncFailure(
        SyncFailureKind.rejected,
        'The write contains fields that are unavailable.',
      );
    }
    final mutation = table.mutationIdColumn;
    final remoteData = {...changes, ?mutation: op.id};
    OfflineData? canonical;
    if (kind == OfflineWrite.create) {
      canonical = (await _remote.insert(
        _remoteName,
        {...remoteData, ..._scope(op.account), _primary: key},
        token: context.token,
        returning: _columns,
        ignoreConflictOn: _primary,
      )).firstOrNull;
      if (canonical == null) {
        canonical = await _remoteRow(context, key);
        if (canonical == null ||
            (mutation != null
                ? canonical[mutation] != op.id
                : !changes.entries.every(
                    (e) => jsonEncode(canonical![e.key]) == jsonEncode(e.value),
                  ))) {
          throw const SyncFailure(
            SyncFailureKind.conflict,
            'A different record already uses this ID.',
          );
        }
      }
    } else {
      final base = op.baseVersion;
      if (base == null) {
        throw const SyncFailure(
          SyncFailureKind.conflict,
          'Refresh the record to obtain its server version.',
        );
      }
      filters[table.versionColumn!] = base;
      if (kind == OfflineWrite.update) {
        canonical = (await _remote.update(
          _remoteName,
          remoteData,
          token: context.token,
          returning: _columns,
          equals: filters,
        )).firstOrNull;
        if (canonical == null && mutation != null) {
          final saved = await _remoteRow(context, key);
          if (saved?[mutation] == op.id) canonical = saved;
        }
        if (canonical == null) throw _versionConflict;
      } else {
        final deleted = await _remote.delete(
          _remoteName,
          token: context.token,
          returning: {_primary},
          equals: filters,
        );
        if (deleted.isEmpty) throw _versionConflict;
      }
    }
    return (txn) => _confirm(txn, op, canonical);
  }

  Future<void> _confirm(
    Transaction txn,
    QueuedWrite op,
    OfflineData? canonical,
  ) async {
    final queue = await _local.getPendingOperations(
      op.account,
      table: _name,
      record: op.record,
      inTransaction: txn,
    );
    final successor = queue
        .skipWhile((item) => item.id != op.id)
        .skip(1)
        .firstOrNull;
    if (canonical == null) {
      await _local.delete(txn, op.account, _name, op.record);
      return;
    }
    final local = await _local.getById(
      op.account,
      _name,
      op.record,
      inTransaction: txn,
    );
    final now = DateTime.now().toUtc();
    final row = successor != null && local != null;
    final version = _version(canonical);
    if (successor != null) await _local.rebase(txn, successor, version);
    await _local.put(
      txn,
      op.account,
      _name,
      OfflineRecord(
        id: op.record,
        data: row ? local.data : _decode(canonical),
        state: row ? local.state : OfflineState.synced,
        lastSyncedAt: now,
        updatedAt: row ? local.updatedAt : now,
        version: version,
        deleted: row && local.deleted,
      ),
    );
  }

  Future<void> _markFailed(
    Transaction txn,
    QueuedWrite op,
    SyncFailure reason,
  ) async {
    final row = await _local.getById(
      op.account,
      _name,
      op.record,
      inTransaction: txn,
    );
    if (row == null) return;
    await _local.put(
      txn,
      op.account,
      _name,
      OfflineRecord(
        id: row.id,
        data: row.data,
        updatedAt: row.updatedAt,
        lastSyncedAt: row.lastSyncedAt,
        version: row.version,
        deleted: row.deleted,
        state: reason.kind == SyncFailureKind.conflict
            ? OfflineState.conflict
            : OfflineState.failed,
      ),
    );
  }

  Future<Future<void> Function()?> _pull(SyncContext context) async {
    final incoming = <String, OfflineData>{};
    Object? cursor;
    var denied = false;
    try {
      while (context.isCurrent() && context.isOnline()) {
        final page = await _remote.fetch(
          _remoteName,
          token: context.token,
          columns: _columns,
          equals: _scope(context.account),
          orderBy: _primary,
          after: cursor,
        );
        if (page.isEmpty) break;
        for (final row in page) {
          final key = row[_primary] as Object;
          incoming[key.toString()] = row;
        }
        final next = page.last[_primary] as Object;
        if (next == cursor) {
          throw const FormatException('Server pagination did not advance.');
        }
        cursor = next;
      }
    } on RemoteRequestException catch (error) {
      if (error.status != 403) rethrow;
      incoming.clear();
      denied = true;
    }
    if (!context.isCurrent() || !context.isOnline()) return null;
    final now = DateTime.now().toUtc();
    final account = context.account;
    await _local.transaction((txn) async {
      if (!context.isCurrent()) return;
      final pending = await _local.getPendingOperations(
        account,
        table: _name,
        inTransaction: txn,
      );
      final protected = pending.map((change) => change.record).toSet();
      for (final item in incoming.entries) {
        if (protected.contains(item.key)) continue;
        await _local.put(
          txn,
          account,
          _name,
          OfflineRecord(
            id: item.key,
            data: _decode(item.value),
            state: OfflineState.synced,
            updatedAt: now,
            lastSyncedAt: now,
            version: _version(item.value),
          ),
        );
      }
    });
    return () async {
      await _local.transaction((txn) async {
        if (!context.isCurrent()) return;
        final pending = await _local.getPendingOperations(
          account,
          table: _name,
          inTransaction: txn,
        );
        final first = <String, QueuedWrite>{};
        for (final item in pending) {
          first.putIfAbsent(item.record, () => item);
        }
        final cached = await _local.getAll(
          account,
          _name,
          inTransaction: txn,
          includeDeleted: true,
        );
        for (final row in cached) {
          if (incoming.containsKey(row.id)) continue;
          final op = first[row.id];
          if (op != null) {
            // A create has no server snapshot to revoke. Keep the user's draft.
            if (op.kind == OfflineWrite.create.name) continue;
            if (!denied && op.retryAt != null) continue;
            if (!op.conflict) {
              await _local.markOperationFailed(
                txn,
                op,
                'The record was removed or is no longer available.',
                conflict: true,
              );
            }
          }
          await _local.delete(txn, account, _name, row.id);
        }
        if (!denied) {
          await _local.saveSync(
            txn,
            account,
            _name,
            now,
            cursor: cursor?.toString(),
          );
        }
      });
      if (denied) {
        throw const SyncFailure(
          SyncFailureKind.rejected,
          'Your account cannot access this collection.',
        );
      }
    };
  }

  OfflineData _decode(OfflineData row) => table.decode?.call(row) ?? row;
  String? _version(OfflineData row) =>
      table.versionColumn == null ? null : row[table.versionColumn]?.toString();

  static const _versionConflict = SyncFailure(
    SyncFailureKind.conflict,
    'The server changed this record or it is no longer available. Review the change.',
  );

  OfflineState _pendingState(OfflineWrite kind) => switch (kind) {
    OfflineWrite.create => OfflineState.pendingCreate,
    OfflineWrite.update => OfflineState.pendingUpdate,
    OfflineWrite.delete => OfflineState.pendingDelete,
  };
}
