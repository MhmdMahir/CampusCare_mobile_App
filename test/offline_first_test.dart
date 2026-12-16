import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:campus_care_app/shared/data_management/local_record_codec.dart';
import 'package:campus_care_app/shared/data_management/offline_first.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _schema = OfflineSchema(
  'entries',
  columns: {'owner_id', 'title', 'version', 'last_operation', 'tag'},
  requiredColumns: {'title'},
);
const _table = OfflineTable(
  _schema,
  ownerColumn: 'owner_id',
  versionColumn: 'version',
  mutationIdColumn: 'last_operation',
  writes: {OfflineWrite.create, OfflineWrite.update, OfflineWrite.delete},
  writableColumns: {'title', 'tag'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late LocalRecordCodec codec;
  late _Server server;
  OfflineFirst? database;
  late StreamController<bool> network;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('rofs-');
    codec = LocalRecordCodec(LocalRecordCodec.randomBytes(32));
    server = _Server();
  });

  Future<void> stop() async {
    if (database == null) return;
    await database!.close();
    await network.close();
    database = null;
  }

  tearDown(() async {
    await stop();
    await directory.delete(recursive: true);
  });

  Future<OfflineFirst> open({
    String owner = 'A',
    OfflineTable table = _table,
    Future<void> Function(bool)? prepare,
    Future<void> Function(String)? expired,
  }) async {
    final sqlite = await openOfflineSqlite(
      'tests',
      directoryPath: directory.path,
    );
    network = StreamController<bool>();
    final offline = OfflineFirst.attach(
      LocalDatabase(sqlite, codec),
      RemoteDatabase(
        'https://example.invalid',
        'sb_publishable_test',
        client: MockClient(server.request),
      ),
      connectivity: network.stream,
    );
    database = offline;
    await offline.registerTable(table);
    network.add(false);
    await _until(offline, (status) => !status.online);
    offline.sync.setSession(
      OfflineSession(
        owner,
        accessToken: () => owner,
        prepare: prepare,
        expired: expired,
      ),
    );
    return offline;
  }

  test(
    'registration, defaults, migration, account-scoped foreign keys and rollback',
    () async {
      const parent = OfflineSchema('parent', columns: {'label'});
      const child = OfflineSchema(
        'child',
        columns: {'parent_id', 'label'},
        references: [OfflineReference('parent_id', 'parent', cascade: true)],
      );
      var db = LocalDatabase(
        await openOfflineSqlite('tests', directoryPath: directory.path),
        codec,
      );
      await db.register(parent);
      await db.register(child);
      Future<void> put(String owner, String table, OfflineData data) =>
          db.transaction(
            (txn) => db.put(
              txn,
              owner,
              table,
              OfflineRecord(
                id: data['id'] as String,
                data: data,
                state: OfflineState.synced,
                updatedAt: DateTime.now(),
              ),
            ),
          );
      await put('A', 'parent', {'id': 'p', 'label': 'private parent'});
      await expectLater(
        put('B', 'child', {'id': 'c', 'parent_id': 'p'}),
        throwsA(isA<Exception>()),
      );
      expect(await db.getAll('B', 'child'), isEmpty);
      await put('A', 'child', {'id': 'c', 'parent_id': 'p'});
      await db.close();

      db = LocalDatabase(
        await openOfflineSqlite('tests', directoryPath: directory.path),
        codec,
      );
      var migrated = false;
      await db.register(
        OfflineSchema(
          'parent',
          columns: {'label'},
          version: 2,
          migrate: (txn, from) async {
            expect(from, 1);
            await txn.execute(
              'ALTER TABLE ofs_data_parent ADD COLUMN documented_extension TEXT',
            );
            migrated = true;
          },
        ),
      );
      expect(migrated, isTrue);
      await db.register(child);
      expect(
        (await db.getById('A', 'parent', 'p'))!.data['label'],
        'private parent',
      );
      await db.transaction((txn) => db.delete(txn, 'A', 'parent', 'p'));
      expect(await db.getAll('A', 'child'), isEmpty);
      await expectLater(
        db.getAll('A', 'unknown;anything'),
        throwsArgumentError,
      );
      await db.close();
    },
  );

  test(
    'repositories create and update survive restart, then replay in order on reconnect',
    () async {
      final first = await open(
        table: const OfflineTable(
          OfflineSchema(
            'entries',
            columns: {'owner_id', 'title', 'version', 'last_operation', 'tag'},
            defaults: {'tag': 'general'},
            requiredColumns: {'title'},
          ),
          ownerColumn: 'owner_id',
          versionColumn: 'version',
          mutationIdColumn: 'last_operation',
          writes: {OfflineWrite.create, OfflineWrite.update},
          writableColumns: {'title', 'tag'},
        ),
      );
      final repository = first.repository('entries');
      expect(await repository.hasSynced, isFalse);
      final result = await repository.create({
        'id': 'entry',
        'title': 'local title',
      });
      expect(result.state, OfflineState.pendingCreate);
      expect(result.data['tag'], 'general');
      await expectLater(
        repository.create({'id': 'entry', 'title': 'duplicate'}),
        throwsA(isA<SyncFailure>()),
      );
      await repository.update('entry', {'title': 'newer title'});
      await expectLater(
        repository.delete('entry'),
        throwsA(isA<SyncFailure>()),
      );
      expect(server.rows, isEmpty);
      await stop();

      final second = await open();
      final reopened = second.repository('entries');
      expect(
        (await reopened.getAll(
          equals: {'tag': 'general'},
          limit: 1,
        )).single.data['title'],
        'newer title',
      );
      expect(await second.local.getPendingOperations('A'), hasLength(2));
      network.add(true);
      await _until(
        second,
        (s) => s.lastSync != null && s.pending.isEmpty && !s.syncing,
      );
      expect(server.rows['entry']?['title'], 'newer title');
      expect(server.writes, ['POST:A:entry', 'PATCH:A:entry']);
      expect((await reopened.getById('entry'))?.state, OfflineState.synced);
    },
  );

  test(
    'repositories delete uses the server version and persists a hidden tombstone',
    () async {
      server.rows['a'] = _row('a', 'A');
      final offline = await open();
      network.add(true);
      await _until(offline, (s) => s.lastSync != null && !s.syncing);
      final repo = offline.repository('entries');
      network.add(false);
      await _until(offline, (s) => !s.online);
      final deleted = await repo.delete('a');
      expect(deleted.state, OfflineState.pendingDelete);
      expect(await repo.getById('a'), isNull);
      expect(
        (await offline.local.getById('A', 'entries', 'a'))?.deleted,
        isTrue,
      );
      expect(server.rows, contains('a'));
      network.add(true);
      await _until(
        offline,
        (s) => server.rows.isEmpty && s.pending.isEmpty && !s.syncing,
      );
      expect(await offline.local.getById('A', 'entries', 'a'), isNull);
    },
  );

  test(
    'single flight preserves newer writes and replays a lost update response',
    () async {
      server.rows['a'] = _row('a', 'A');
      final offline = await open();
      network.add(true);
      await _until(offline, (s) => s.lastSync != null && !s.syncing);
      final repo = offline.repository('entries');
      server.changeEntered = Completer<void>();
      server.releaseChange = Completer<void>();
      server.loseResponse = true;
      await repo.update('a', {'title': 'first'});
      await server.changeEntered!.future;
      final flight = offline.syncNow();
      expect(identical(flight, offline.syncNow()), isTrue);
      await repo.update('a', {'title': 'second'});
      server.releaseChange!.complete();
      await flight;
      await _until(offline, (s) => s.pending.any((op) => op.attempts == 1));
      expect((await repo.getById('a'))!.data['title'], 'second');
      await offline.syncNow();
      await _until(offline, (s) => s.pending.isEmpty && !s.syncing);
      expect(server.rows['a']?['title'], 'second');
      expect(server.rows['a']?['version'], 3);
    },
  );

  test(
    'atomic version mismatch preserves conflict until server copy is chosen',
    () async {
      server.rows['a'] = _row('a', 'A');
      final offline = await open();
      network.add(true);
      await _until(offline, (s) => s.lastSync != null && !s.syncing);
      final repo = offline.repository('entries');
      network.add(false);
      await _until(offline, (s) => !s.online);
      await repo.update('a', {'title': 'local edit'});
      server.rows['a']!.addAll({'title': 'server edit', 'version': 2});
      network.add(true);
      await _until(
        offline,
        (s) => s.pending.any((op) => op.conflict) && !s.syncing,
      );
      expect((await repo.getById('a'))?.state, OfflineState.conflict);
      expect(server.rows['a']?['title'], 'server edit');
      await repo.keepServer('a');
      await offline.syncNow();
      expect((await repo.getById('a'))?.data['title'], 'server edit');
    },
  );

  test(
    'revoked visibility evicts cached rows and preserves rejected operations',
    () async {
      server.rows['a'] = _row('a', 'A');
      final offline = await open();
      network.add(true);
      await _until(offline, (s) => s.lastSync != null && !s.syncing);
      final repo = offline.repository('entries');
      expect(await repo.hasSynced, isTrue);
      server.denied = true;
      await repo.update('a', {'title': 'private local edit'});
      await _until(
        offline,
        (s) => s.pending.any((op) => op.conflict) && !s.syncing,
      );
      expect(await repo.getAll(), isEmpty);
      expect(
        offline.sync.status.value.pending.single.payload['title'],
        'private local edit',
      );
      await repo.keepServer('a');
      expect(await offline.local.getPendingOperations('A'), isEmpty);
    },
  );

  test(
    'remote validation rejection is recoverable and failed writes stay queued',
    () async {
      final offline = await open();
      final repo = offline.repository('entries');
      server.rejectWrites = true;
      await repo.create({'id': 'a', 'title': 'queued'});
      network.add(true);
      await _until(
        offline,
        (s) => s.pending.any((op) => op.error != null) && !s.syncing,
      );
      expect((await repo.getById('a'))?.state, OfflineState.failed);
      expect(server.rows, isEmpty);
      server.rejectWrites = false;
      await repo.retry(
        (await offline.local.getPendingOperations('A')).single.id,
      );
      await _until(offline, (s) => s.pending.isEmpty && !s.syncing);
      expect(server.rows, contains('a'));
    },
  );

  test(
    'account switch during remote confirmation never uploads work as another user',
    () async {
      final offline = await open();
      final repo = offline.repository('entries');
      await repo.create({'id': 'a', 'title': 'Only A'});
      server.changeEntered = Completer<void>();
      server.releaseChange = Completer<void>();
      network.add(true);
      await server.changeEntered!.future;
      offline.sync.setSession(const OfflineSession('B', accessToken: _tokenB));
      await repo.create({'id': 'b', 'title': 'Only B'});
      server.releaseChange!.complete();
      await _until(
        offline,
        (s) =>
            s.account == 'B' &&
            s.lastSync != null &&
            s.pending.isEmpty &&
            !s.syncing,
      );
      expect(server.writes, ['POST:A:a', 'POST:B:b']);
      expect((await repo.getAll()).single.id, 'b');
      expect(
        (await offline.local.getPendingOperations('A')).single.record,
        'a',
      );
    },
  );

  test('remote success survives a rolled-back local confirmation', () async {
    final offline = await open();
    final receipt = <String>{};
    var interrupt = true;
    await offline.registerCustom(
      const OfflineSchema('custom', columns: {'title'}),
      SyncJob(
        'custom',
        push: (context, operation) async {
          receipt.add(operation.id);
          expect(context.token, 'A');
          return (txn) async {
            await offline.local.put(
              txn,
              'A',
              'custom',
              OfflineRecord(
                id: operation.record,
                data: operation.payload,
                state: OfflineState.synced,
                updatedAt: DateTime.now(),
              ),
            );
            if (interrupt) {
              interrupt = false;
              throw StateError(
                'Interrupted before committing local confirmation',
              );
            }
          };
        },
      ),
    );
    await offline.local.transaction((txn) async {
      final now = DateTime.now();
      final op = QueuedWrite(
        id: 'receipt-1',
        account: 'A',
        table: 'custom',
        record: 'row-1',
        kind: 'create',
        payload: {'id': 'row-1', 'title': 'Local work'},
        createdAt: now,
      );
      await offline.local.put(
        txn,
        'A',
        'custom',
        OfflineRecord(
          id: op.record,
          data: op.payload,
          state: OfflineState.pendingCreate,
          updatedAt: now,
        ),
      );
      await offline.local.enqueueOperation(txn, op);
    });
    network.add(true);
    await _until(
      offline,
      (s) => s.pending.any((op) => op.attempts == 1) && !s.syncing,
    );
    expect(
      (await offline.local.getById('A', 'custom', 'row-1'))?.state,
      OfflineState.pendingCreate,
    );
    expect(receipt, {'receipt-1'});
    await offline.syncNow();
    expect(
      (await offline.local.getById('A', 'custom', 'row-1'))?.state,
      OfflineState.synced,
    );
    expect(offline.sync.status.value.pending, isEmpty);
    expect(receipt, {'receipt-1'});
  });

  test('a 401 refreshes the active session once before replay', () async {
    var renewed = false;
    var forced = 0;
    server.rejectToken = 'A';
    final offline = await open();
    offline.sync.setSession(
      OfflineSession(
        'A',
        accessToken: () => renewed ? 'fresh-A' : 'A',
        prepare: (force) async {
          if (force) {
            renewed = true;
            forced++;
          }
        },
      ),
    );
    final repo = offline.repository('entries');
    await repo.create({'id': 'a', 'title': 'queued'});
    network.add(true);
    await _until(
      offline,
      (s) => s.lastSync != null && s.pending.isEmpty && !s.syncing,
    );
    expect(forced, 1);
    expect(server.writes, ['POST:A:a']);
  });
}

String _tokenB() => 'B';

Future<void> _until(
  OfflineFirst db,
  bool Function(SyncStatus) condition,
) async {
  final status = db.sync.status;
  if (condition(status.value)) return;
  final done = Completer<void>();
  void listener() {
    if (!done.isCompleted && condition(status.value)) done.complete();
  }

  status.addListener(listener);
  try {
    await done.future.timeout(const Duration(seconds: 8));
  } finally {
    status.removeListener(listener);
  }
}

OfflineData _row(String id, String owner) => {
  'id': id,
  'owner_id': owner,
  'title': 'remote title',
  'version': 1,
};

class _Server {
  final rows = <String, OfflineData>{};
  final writes = <String>[];
  Completer<void>? changeEntered, releaseChange;
  bool loseResponse = false, denied = false, rejectWrites = false;
  String? rejectToken;

  Future<http.Response> request(http.Request request) async {
    final token = request.headers['authorization']!.split(' ').last;
    if (token == rejectToken) return _json({}, 401);
    final owner = token.replaceFirst('fresh-', '');
    if (denied) return _json({}, 403);
    final query = request.url.queryParameters;
    bool visible(OfflineData row) => row['owner_id'] == owner;
    String? value(String column) => query[column]?.substring(3);
    if (request.method == 'GET') {
      final id = value('id');
      final available = rows.values.where(visible);
      return _json(
        id == null
            ? available.toList()
            : available
                  .where(
                    (row) => query['id']!.startsWith('gt.')
                        ? (row['id'] as String).compareTo(id) > 0
                        : row['id'] == id,
                  )
                  .toList(),
      );
    }
    if (rejectWrites) return _json({'code': '23514'}, 400);
    final data = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as OfflineData;
    final id = (data['id'] ?? value('id')) as String;
    if (request.method == 'POST') {
      if (rows.containsKey(id)) return _json([]);
      if (data['owner_id'] != owner) return _json({}, 403);
      rows[id] = {...data, 'version': 1};
    } else {
      final current = rows[id];
      if (current == null ||
          !visible(current) ||
          current['version'].toString() != value('version')) {
        return _json([]);
      }
      if (request.method == 'DELETE') {
        rows.remove(id);
      } else {
        rows[id] = {
          ...current,
          ...data,
          'version': (current['version'] as int) + 1,
        };
      }
    }
    writes.add('${request.method}:$owner:$id');
    if (changeEntered case final entered? when !entered.isCompleted) {
      entered.complete();
      await releaseChange!.future;
    }
    if (loseResponse) {
      loseResponse = false;
      throw http.ClientException('Connection interrupted');
    }
    return _json([
      rows[id] ?? {'id': id},
    ]);
  }

  http.Response _json(Object value, [int status = 200]) => http.Response(
    jsonEncode(value),
    status,
    headers: {'Content-Type': 'application/json'},
  );
}
