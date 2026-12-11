import 'package:sqflite_common/sqlite_api.dart';

import 'local_database_io.dart'
    if (dart.library.js_interop) 'local_database_web.dart'
    as platform;
import 'local_record_codec.dart';

typedef OfflineData = Map<String, dynamic>;

enum OfflineWrite { create, update, delete }

enum OfflineState {
  synced,
  pendingCreate,
  pendingUpdate,
  pendingDelete,
  failed,
  conflict,
}

/// A persisted relationship to another registered collection. Only the key is
/// stored in clear text so SQLite can enforce same-account foreign keys.
class OfflineReference {
  const OfflineReference(
    this.column,
    this.target, {
    this.required = true,
    this.cascade = false,
  });

  final String column;
  final String target;
  final bool required;
  final bool cascade;
}

class OfflineSchema {
  const OfflineSchema(
    this.name, {
    this.primaryKey = 'id',
    required this.columns,
    this.requiredColumns = const {},
    this.defaults = const {},
    this.references = const [],
    this.version = 1,
    this.migrate,
  });

  final String name;
  final String primaryKey;
  final Set<String> columns;
  final Set<String> requiredColumns;
  final OfflineData defaults;
  final List<OfflineReference> references;
  final int version;
  final Future<void> Function(Transaction db, int fromVersion)? migrate;

  void checkColumns(Iterable<String> names) {
    for (final name in names) {
      if (name != primaryKey && !columns.contains(name)) {
        throw ArgumentError.value(name, 'column', 'Unregistered column');
      }
    }
  }
}

class OfflineRecord {
  const OfflineRecord({
    required this.id,
    required this.data,
    required this.state,
    required this.updatedAt,
    this.lastSyncedAt,
    this.version,
    this.deleted = false,
  });

  final String id;
  final OfflineData data;
  final OfflineState state;
  final DateTime updatedAt;
  final DateTime? lastSyncedAt;
  final String? version;
  final bool deleted;
}

class QueuedWrite {
  const QueuedWrite({
    required this.id,
    required this.account,
    required this.table,
    required this.record,
    required this.kind,
    required this.payload,
    required this.createdAt,
    this.slot,
    this.baseVersion,
    this.attempts = 0,
    this.retryAt,
    this.error,
    this.conflict = false,
  });

  final String id, account, table, record, kind;
  final OfflineData payload;
  final DateTime createdAt;
  final String? slot, baseVersion, error;
  final int attempts;
  final DateTime? retryAt;
  final bool conflict;
}

const legacyRecordsTable = 'local_records';
final _identifier = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');

String checkedIdentifier(String value) {
  if (!_identifier.hasMatch(value)) {
    throw ArgumentError.value(
      value,
      'identifier',
      'Invalid database identifier',
    );
  }
  return value;
}

String _physical(String name) => 'ofs_data_${checkedIdentifier(name)}';
String _iso(DateTime value) => value.toUtc().toIso8601String();
DateTime? _date(Object? value) =>
    value == null ? null : DateTime.parse(value as String);

Future<Database> openOfflineSqlite(
  String namespace, {
  String? directoryPath,
}) async {
  final path = await platform.databasePath(
    'campuscare-$namespace',
    directoryPath,
  );
  return platform.sqliteFactory.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 2,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE local_records (
            store_name TEXT NOT NULL,
            record_id TEXT NOT NULL,
            payload TEXT NOT NULL,
            PRIMARY KEY (store_name, record_id)
          ) WITHOUT ROWID
        ''');
        await _createOfflineMetadata(db);
      },
      onUpgrade: (db, oldVersion, _) async {
        if (oldVersion < 2) await _createOfflineMetadata(db);
      },
    ),
  );
}

Future<void> _createOfflineMetadata(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE ofs_queue (
      sequence INTEGER PRIMARY KEY AUTOINCREMENT,
      operation_id TEXT NOT NULL UNIQUE,
      account_id TEXT NOT NULL,
      table_name TEXT NOT NULL,
      record_id TEXT NOT NULL,
      kind TEXT NOT NULL,
      slot TEXT,
      payload TEXT NOT NULL,
      base_version TEXT,
      retry_count INTEGER NOT NULL DEFAULT 0,
      retry_at TEXT,
      created_at TEXT NOT NULL,
      status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'failed', 'conflict')),
      last_error TEXT,
      UNIQUE (account_id, table_name, slot)
    )
  ''');
  await db.execute(
    'CREATE INDEX ofs_queue_account ON ofs_queue(account_id, sequence)',
  );
  await db.execute('''
    CREATE INDEX ofs_queue_record
      ON ofs_queue(account_id, table_name, record_id, sequence)
  ''');
  await db.execute('''
    CREATE TABLE ofs_sync (
      account_id TEXT NOT NULL,
      table_name TEXT NOT NULL,
      last_sync_cursor TEXT,
      last_successful_sync TEXT NOT NULL,
      PRIMARY KEY (account_id, table_name)
    ) WITHOUT ROWID
  ''');
  await db.execute('''
    CREATE TABLE ofs_schema (
      table_name TEXT PRIMARY KEY,
      version INTEGER NOT NULL
    ) WITHOUT ROWID
  ''');
}

class LocalDatabase {
  LocalDatabase(this._db, this._codec);

  final Database _db;
  final LocalRecordCodec _codec;
  final Map<String, OfflineSchema> _schemas = {};

  Future<T> transaction<T>(Future<T> Function(Transaction) action) =>
      _db.transaction(action);

  Future<void> register(OfflineSchema schema) async {
    final name = _physical(schema.name);
    checkedIdentifier(schema.primaryKey);
    schema.columns.forEach(checkedIdentifier);
    schema.checkColumns([...schema.requiredColumns, ...schema.defaults.keys]);
    for (final reference in schema.references) {
      schema.checkColumns([reference.column]);
      checkedIdentifier(reference.column);
      if (reference.target != schema.name) _schema(reference.target);
    }
    if (_schemas.containsKey(schema.name)) {
      throw StateError('Collection ${schema.name} is already registered.');
    }
    if (schema.version < 1) throw ArgumentError.value(schema.version);
    await transaction((db) async {
      final rows = await db.query(
        'ofs_schema',
        where: 'table_name = ?',
        whereArgs: [schema.name],
      );
      if (rows.isEmpty) {
        final referenceColumns = [
          for (final ref in schema.references)
            'ref_${ref.column} TEXT ${ref.required ? 'NOT NULL' : ''}',
        ];
        final constraints = [
          'PRIMARY KEY (account_id, record_id)',
          for (final ref in schema.references)
            'FOREIGN KEY (account_id, ref_${ref.column}) '
                'REFERENCES ${_physical(ref.target)}(account_id, record_id) '
                '${ref.cascade ? 'ON DELETE CASCADE' : ''} DEFERRABLE INITIALLY DEFERRED',
        ];
        await db.execute('''
          CREATE TABLE $name (
            account_id TEXT NOT NULL,
            record_id TEXT NOT NULL,
            payload TEXT NOT NULL,
            local_sync_status TEXT NOT NULL,
            local_updated_at TEXT NOT NULL,
            last_synced_at TEXT,
            server_version TEXT,
            is_deleted INTEGER NOT NULL DEFAULT 0 CHECK (is_deleted IN (0, 1)),
            ${[...referenceColumns, ...constraints].join(', ')}
          ) WITHOUT ROWID
        ''');
        for (final ref in schema.references) {
          await db.execute(
            'CREATE INDEX ${name}_${ref.column} ON $name(account_id, ref_${ref.column})',
          );
        }
        await db.insert('ofs_schema', {
          'table_name': schema.name,
          'version': schema.version,
        });
      } else {
        final previous = rows.single['version'] as int;
        if (previous > schema.version) {
          throw StateError('Local collection requires a newer app.');
        }
        if (previous == schema.version) return;
        final migrate = schema.migrate;
        if (migrate == null) {
          throw StateError('Supply a migration for ${schema.name}.');
        }
        await migrate(db, previous);
        await db.update(
          'ofs_schema',
          {'version': schema.version},
          where: 'table_name = ?',
          whereArgs: [schema.name],
        );
      }
    });
    _schemas[schema.name] = schema;
  }

  OfflineSchema _schema(String table) =>
      _schemas[table] ??
      (throw ArgumentError.value(table, 'table', 'Unregistered collection'));

  String _key(String scope, String account, String id) =>
      '${scope.length}:$scope${account.length}:$account$id';

  OfflineRecord _decode(
    String account,
    String table,
    Map<String, Object?> row,
  ) {
    final id = row['record_id'] as String;
    return OfflineRecord(
      id: id,
      data:
          _codec.decode(_key(table, account, id), row['payload'] as String)
              as OfflineData,
      state: OfflineState.values.byName(row['local_sync_status'] as String),
      updatedAt: _date(row['local_updated_at'])!,
      lastSyncedAt: _date(row['last_synced_at']),
      version: row['server_version'] as String?,
      deleted: row['is_deleted'] == 1,
    );
  }

  Future<List<OfflineRecord>> getAll(
    String account,
    String table, {
    DatabaseExecutor? inTransaction,
    bool includeDeleted = false,
    int? limit,
    int? offset,
  }) async {
    _schema(table);
    final rows = await (inTransaction ?? _db).query(
      _physical(table),
      where: 'account_id = ?${includeDeleted ? '' : ' AND is_deleted = 0'}',
      whereArgs: [account],
      orderBy: 'record_id',
      limit: limit,
      offset: offset,
    );
    return rows.map((row) => _decode(account, table, row)).toList();
  }

  Future<OfflineRecord?> getById(
    String account,
    String table,
    String id, {
    DatabaseExecutor? inTransaction,
  }) async {
    _schema(table);
    final rows = await (inTransaction ?? _db).query(
      _physical(table),
      where: 'account_id = ? AND record_id = ?',
      whereArgs: [account, id],
    );
    return rows.isEmpty ? null : _decode(account, table, rows.single);
  }

  Future<void> put(
    Transaction db,
    String account,
    String table,
    OfflineRecord record,
  ) async {
    final schema = _schema(table);
    schema.checkColumns(record.data.keys);
    final id = record.data[schema.primaryKey];
    if ((id is! String && id is! int) ||
        id.toString() != record.id ||
        record.id.isEmpty) {
      throw ArgumentError('The row does not match the registered primary key.');
    }
    for (final name in schema.requiredColumns) {
      if (record.data[name] == null) {
        throw ArgumentError('Missing required column $name.');
      }
    }
    final values = {
      'account_id': account,
      'record_id': record.id,
      'payload': _codec.encode(_key(table, account, record.id), record.data),
      'local_sync_status': record.state.name,
      'local_updated_at': _iso(record.updatedAt),
      'last_synced_at': record.lastSyncedAt == null
          ? null
          : _iso(record.lastSyncedAt!),
      'server_version': record.version,
      'is_deleted': record.deleted ? 1 : 0,
      for (final ref in schema.references)
        'ref_${ref.column}': record.data[ref.column]?.toString(),
    };
    // Updating in place avoids REPLACE's implicit delete and FK cascades.
    final matched = await db.update(
      _physical(table),
      values,
      where: 'account_id = ? AND record_id = ?',
      whereArgs: [account, record.id],
    );
    if (matched == 0) await db.insert(_physical(table), values);
  }

  Future<void> delete(
    Transaction db,
    String account,
    String table,
    String id,
  ) async {
    _schema(table);
    await db.delete(
      _physical(table),
      where: 'account_id = ? AND record_id = ?',
      whereArgs: [account, id],
    );
  }

  Future<void> enqueueOperation(Transaction db, QueuedWrite op) async {
    _schema(op.table);
    await db.insert('ofs_queue', {
      'operation_id': op.id,
      'account_id': op.account,
      'table_name': op.table,
      'record_id': op.record,
      'kind': op.kind,
      'slot': op.slot,
      'payload': _codec.encode(_key('queue', op.account, op.id), {
        'data': op.payload,
        'error': op.error,
      }),
      'base_version': op.baseVersion,
      'retry_count': op.attempts,
      'retry_at': op.retryAt == null ? null : _iso(op.retryAt!),
      'created_at': _iso(op.createdAt),
      'status': op.conflict
          ? 'conflict'
          : (op.error == null ? 'pending' : 'failed'),
    });
  }

  Future<List<QueuedWrite>> getPendingOperations(
    String account, {
    DatabaseExecutor? inTransaction,
    String? table,
    String? record,
  }) async {
    final rows = await (inTransaction ?? _db).query(
      'ofs_queue',
      where: [
        'account_id = ?',
        if (table != null) 'table_name = ?',
        if (record != null) 'record_id = ?',
      ].join(' AND '),
      whereArgs: [account, ?table, ?record],
      orderBy: 'sequence',
    );
    return rows.map((row) {
      final id = row['operation_id'] as String;
      final content =
          _codec.decode(_key('queue', account, id), row['payload'] as String)
              as OfflineData;
      return QueuedWrite(
        id: id,
        account: account,
        table: row['table_name'] as String,
        record: row['record_id'] as String,
        kind: row['kind'] as String,
        slot: row['slot'] as String?,
        payload: content['data'] as OfflineData,
        baseVersion: row['base_version'] as String?,
        createdAt: _date(row['created_at'])!,
        attempts: row['retry_count'] as int,
        retryAt: _date(row['retry_at']),
        error: content['error'] as String?,
        conflict: row['status'] == 'conflict',
      );
    }).toList();
  }

  Future<void> markOperationSynced(Transaction db, QueuedWrite op) async {
    await db.delete(
      'ofs_queue',
      where: 'account_id = ? AND operation_id = ?',
      whereArgs: [op.account, op.id],
    );
  }

  Future<void> rebase(Transaction db, QueuedWrite op, String? version) async {
    await db.update(
      'ofs_queue',
      {'base_version': version},
      where: 'account_id = ? AND operation_id = ?',
      whereArgs: [op.account, op.id],
    );
  }

  Future<void> markOperationFailed(
    Transaction db,
    QueuedWrite op,
    String error, {
    DateTime? retryAt,
    bool conflict = false,
  }) => _setOperationState(
    db,
    op,
    status: conflict ? 'conflict' : (retryAt == null ? 'failed' : 'pending'),
    attempts: op.attempts + 1,
    retryAt: retryAt,
    error: retryAt == null ? error : null,
    lastError: error,
  );

  Future<void> retryOperation(Transaction db, QueuedWrite op) =>
      _setOperationState(db, op, status: 'pending', attempts: 0);

  Future<void> _setOperationState(
    Transaction db,
    QueuedWrite op, {
    required String status,
    required int attempts,
    DateTime? retryAt,
    String? error,
    String? lastError,
  }) async {
    final key = _key('queue', op.account, op.id);
    await db.update(
      'ofs_queue',
      {
        'payload': _codec.encode(key, {'data': op.payload, 'error': error}),
        'retry_count': attempts,
        'retry_at': retryAt == null ? null : _iso(retryAt),
        'status': status,
        'last_error': lastError == null
            ? null
            : _codec.encode('$key/error', lastError),
      },
      where: 'account_id = ? AND operation_id = ?',
      whereArgs: [op.account, op.id],
    );
  }

  Future<void> saveSync(
    Transaction db,
    String account,
    String table,
    DateTime time, {
    String? cursor,
  }) async {
    await db.insert('ofs_sync', {
      'account_id': account,
      'table_name': table,
      'last_sync_cursor': cursor,
      'last_successful_sync': _iso(time),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<({DateTime lastSync, String? cursor})?> readSync(
    String account,
    String table,
  ) async {
    final rows = await _db.query(
      'ofs_sync',
      where: 'account_id = ? AND table_name = ?',
      whereArgs: [account, table],
    );
    if (rows.isEmpty) return null;
    return (
      lastSync: _date(rows.single['last_successful_sync'])!,
      cursor: rows.single['last_sync_cursor'] as String?,
    );
  }

  /// The v1 projection remains readable with its original AES-GCM binding.
  Future<List<({String id, Object? value})>> legacyRows(
    DatabaseExecutor db,
    String store,
  ) async {
    final rows = await db.query(
      legacyRecordsTable,
      where: 'store_name = ?',
      whereArgs: [store],
    );
    return [
      for (final row in rows)
        (
          id: row['record_id'] as String,
          value: _codec.decode(
            '$store/${row['record_id']}',
            row['payload'] as String,
          ),
        ),
    ];
  }

  Future<Object?> readLegacy(
    String store,
    String id, {
    DatabaseExecutor? inTransaction,
  }) async {
    final rows = await (inTransaction ?? _db).query(
      legacyRecordsTable,
      where: 'store_name = ? AND record_id = ?',
      whereArgs: [store, id],
    );
    return rows.isEmpty
        ? null
        : _codec.decode('$store/$id', rows.single['payload'] as String);
  }

  Future<void> putLegacy(
    Transaction db,
    String store,
    String id,
    Object? value,
  ) async {
    await db.insert(legacyRecordsTable, {
      'store_name': store,
      'record_id': id,
      'payload': _codec.encode('$store/$id', value),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteLegacy(Transaction db, String store, String id) async {
    await db.delete(
      legacyRecordsTable,
      where: 'store_name = ? AND record_id = ?',
      whereArgs: [store, id],
    );
  }

  Future<void> close() => _db.close();
}
