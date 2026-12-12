import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../shared/data_management/offline_first.dart';
import '../../shared/services/supabase_auth_service.dart';
import 'admin_data_operation.dart';

const _tables = <OfflineTable>[
  OfflineTable(
    OfflineSchema(
      'admin_users',
      primaryKey: 'user_id',
      columns: {'auth_id', 'name', 'email', 'role', 'created_at'},
      requiredColumns: {'name', 'email', 'role'},
    ),
    remoteTable: 'users',
  ),
  OfflineTable(
    OfflineSchema(
      'admin_categories',
      primaryKey: 'category_id',
      columns: {'name', 'description'},
      requiredColumns: {'name'},
    ),
    remoteTable: 'categories',
  ),
  OfflineTable(
    OfflineSchema(
      'admin_venues',
      primaryKey: 'venue_id',
      columns: {'building', 'floor', 'room_code', 'latitude', 'longitude'},
      requiredColumns: {'building'},
    ),
    remoteTable: 'venues',
  ),
  OfflineTable(
    OfflineSchema(
      'admin_reports',
      primaryKey: 'report_id',
      columns: {
        'reporter_id',
        'category_id',
        'venue_id',
        'title',
        'description',
        'photo_url',
        'status',
        'rejection_reason',
        'reviewed_by',
        'created_at',
        'updated_at',
      },
      requiredColumns: {'reporter_id', 'category_id', 'venue_id', 'title'},
    ),
    remoteTable: 'reports',
  ),
  OfflineTable(
    OfflineSchema(
      'admin_tasks',
      primaryKey: 'task_id',
      columns: {
        'report_id',
        'created_by',
        'assigned_to',
        'description',
        'priority',
        'due_date',
        'status',
        'created_at',
        'completed_at',
      },
      requiredColumns: {'report_id', 'created_by', 'priority', 'status'},
    ),
    remoteTable: 'tasks',
  ),
  OfflineTable(
    OfflineSchema(
      'admin_task_submissions',
      primaryKey: 'submission_id',
      columns: {
        'task_id',
        'submitted_by',
        'details',
        'photo_url',
        'submitted_at',
        'status',
        'rejection_reason',
        'reviewed_by',
        'reviewed_at',
      },
      requiredColumns: {'task_id', 'submitted_by', 'details'},
    ),
    remoteTable: 'task_submissions',
  ),
];

abstract final class AdminSession {
  static final changes = ValueNotifier(0);

  static OfflineFirst? _active;

  static DateTime? _seen;

  static final _repositories = <String, OfflineRepository>{};

  static bool get isActive => _active != null;

  static OfflineFirst get offline =>
      _active ?? (throw StateError('Call start after login.'));

  static bool get hasPending =>
      _active?.sync.status.value.pending.isNotEmpty ?? false;

  static ValueListenable<SyncStatus>? get status => _active?.sync.status;

  static OfflineRepository collection(String name) =>
      _repositories[name] ?? (throw StateError('Call start after login.'));

  @visibleForTesting
  static Future<void> use(OfflineFirst offline) async {
    if (identical(_active, offline)) return;
    for (final table in _tables) {
      final repository = OfflineRepository(
        table,
        offline.local,
        offline.remote,
        offline.sync,
      );
      await offline.registerCustom(
        table.schema,
        SyncJob(
          table.schema.name,
          push: AdminDataOperation.push,
          stagePull: repository.job.stagePull,
        ),
      );
      _repositories[table.schema.name] = repository;
    }
    _active = offline;
    offline.sync.status.addListener(_onStatus);
  }

  static Future<void> start(String adminId) async {
    final offline = await OfflineFirst.initialize(
      namespace: 'admin',
      remote: RemoteDatabase(
        SupabaseAuthService.url,
        SupabaseAuthService.publishableKey,
      ),
    );
    await use(offline);
    final auth = Supabase.instance.client.auth;
    offline.sync.setSession(
      OfflineSession(
        adminId,
        accessToken: () =>
            auth.currentSession?.accessToken ??
            (throw const SyncFailure(
              SyncFailureKind.expired,
              'Sign in again.',
            )),
        prepare: (force) async {
          if (force) await auth.refreshSession();
        },
      ),
    );
  }

  static Future<void> syncNow() => _active?.syncNow() ?? Future.value();

  static void syncSoon() {
    final offline = _active;
    if (offline != null) unawaited(offline.sync.syncNow(manual: false));
  }

  static void _onStatus() {
    final last = _active?.sync.status.value.lastSync;
    if (last == _seen) return;
    _seen = last;
    changes.value++;
  }

  static Future<void> stop() async {
    final offline = _active;
    _active = null;
    _seen = null;
    _repositories.clear();
    if (offline == null) return;
    offline.sync.status.removeListener(_onStatus);
    offline.sync.setSession(null);
    await offline.close();
  }

  static final direct = RemoteDatabase(
    SupabaseAuthService.url,
    SupabaseAuthService.publishableKey,
  );

  static String get token =>
      Supabase.instance.client.auth.currentSession?.accessToken ??
      (throw const SyncFailure(SyncFailureKind.expired, 'Sign in again.'));
}
