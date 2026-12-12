import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'local_database.dart';
import 'local_record_codec.dart';
import 'offline_repository.dart';
import 'remote_database.dart';
import 'sync_manager.dart';

export 'local_database.dart';
export 'offline_repository.dart';
export 'remote_database.dart';
export 'sync_manager.dart';

class OfflineFirst {
  OfflineFirst.attach(
    this.local,
    this.remote, {
    Stream<bool>? connectivity,
    Duration interval = const Duration(seconds: 30),
  }) : sync = SyncManager(
         local,
         connectivity: connectivity,
         interval: interval,
       );

  final LocalDatabase local;
  final RemoteDatabase remote;
  final SyncManager sync;
  final _repositories = <String, OfflineRepository>{};
  static OfflineFirst? _instance;
  static Future<OfflineFirst>? _opening;
  Future<void>? _closing;

  static OfflineFirst get instance =>
      _instance ??
      (throw StateError('Initialize OfflineFirst at application startup.'));

  static const secureStorage = FlutterSecureStorage(
    mOptions: MacOsOptions(usesDataProtectionKeychain: false),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  static Future<LocalDatabase> openLocal(String namespace) async {
    final keyName = 'campuscare-$namespace-cache-key';
    var key = await secureStorage.read(key: keyName);
    if (key == null) {
      key = base64Encode(LocalRecordCodec.randomBytes(32));
      await secureStorage.write(key: keyName, value: key);
    }
    final bytes = base64Decode(key);
    if (bytes.length != 32) {
      throw StateError('The saved encryption key is invalid.');
    }
    final db = await openOfflineSqlite(namespace);
    return LocalDatabase(db, LocalRecordCodec(bytes));
  }

  static Future<OfflineFirst> initialize({
    required String namespace,
    required RemoteDatabase remote,
  }) => _opening ??= _initialize(namespace, remote);

  static Future<OfflineFirst> _initialize(
    String namespace,
    RemoteDatabase remote,
  ) async {
    try {
      return _instance = OfflineFirst.attach(
        await openLocal(namespace),
        remote,
      );
    } catch (_) {
      _opening = null;
      remote.close();
      rethrow;
    }
  }

  Future<void> registerTable(OfflineTable table) async {
    final repository = OfflineRepository(table, local, remote, sync);
    await local.register(table.schema);
    sync.register(repository.job);
    _repositories[table.schema.name] = repository;
    if (sync.account != null) sync.changed();
  }

  Future<void> registerCustom(OfflineSchema schema, SyncJob job) async {
    if (schema.name != job.table) {
      throw ArgumentError('The job must match the local collection.');
    }
    await local.register(schema);
    sync.register(job);
    if (sync.account != null) sync.changed();
  }

  OfflineRepository repository(String table) =>
      _repositories[table] ??
      (throw ArgumentError.value(
        table,
        'table',
        'Register a table with the CRUD repository first.',
      ));

  Future<void> syncNow() => sync.syncNow();

  Future<void> close() => _closing ??= _close();

  Future<void> _close() async {
    try {
      await sync.close();
    } finally {
      try {
        await local.close();
      } finally {
        remote.close();
        if (identical(_instance, this)) {
          _instance = null;
          _opening = null;
        }
      }
    }
  }
}
