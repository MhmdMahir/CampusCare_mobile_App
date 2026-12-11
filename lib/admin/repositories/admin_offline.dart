import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/offline_first/offline_first.dart';
import '../../shared/services/supabase_auth_service.dart';
import 'repositories.dart';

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
  OfflineTable(
    OfflineSchema(
      'admin_notifications',
      primaryKey: 'notification_id',
      columns: {
        'recipient_id',
        'report_id',
        'task_id',
        'type',
        'message',
        'is_read',
        'created_at',
      },
      requiredColumns: {'recipient_id', 'type', 'message'},
    ),
    remoteTable: 'notifications',
    ownerColumn: 'recipient_id',
  ),
];

abstract final class AdminOffline {
  static OfflineFirst? _active;
  static DateTime? _seen;

  static bool get isActive => _active != null;

  static bool get online => _active?.sync.online ?? true;

  static ValueListenable<SyncStatus>? get status => _active?.sync.status;

  static OfflineRepository collection(String name) =>
      (_active ?? (throw StateError('Call AdminOffline.start after login.')))
          .repository(name);

  static Future<void> start(String adminId) async {
    final offline = await OfflineFirst.initialize(
      namespace: 'admin',
      remote: RemoteDatabase(
        SupabaseAuthService.url,
        SupabaseAuthService.publishableKey,
      ),
    );
    if (!identical(_active, offline)) {
      for (final table in _tables) {
        await offline.registerTable(table);
      }
      _active = offline;
      offline.sync.status.addListener(_onStatus);
    }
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
    Repos.changes.value++;
  }

  static Future<void> stop() async {
    final offline = _active;
    _active = null;
    _seen = null;
    if (offline == null) return;
    offline.sync.status.removeListener(_onStatus);
    offline.sync.setSession(null);
    await offline.close();
  }
}
