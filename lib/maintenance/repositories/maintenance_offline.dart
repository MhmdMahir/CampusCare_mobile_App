import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../shared/data_management/offline_first.dart';
import '../../shared/services/supabase_auth_service.dart';
import '../models/app_notification.dart';
import '../models/maintenance_task.dart';
import '../models/task_submission.dart';
import '../models/user_profile.dart';
import '../services/notification_service.dart';
import '../services/task_service.dart';
import '../services/user_service.dart';
import '../utils/errors.dart';

class PendingPhoto {
  const PendingPhoto({required this.bytes, required this.name, this.mimeType});

  final Uint8List bytes;
  final String name;
  final String? mimeType;
}

class CachedTaskDetail {
  const CachedTaskDetail({
    required this.task,
    this.latestSubmission,
    this.pendingDetails,
  });

  final MaintenanceTask task;
  final TaskSubmission? latestSubmission;
  final String? pendingDetails;
}

class CachedProfile {
  const CachedProfile({required this.profile, required this.completedCount});

  final UserProfile profile;
  final int completedCount;
}

SyncFailure? classifySyncError(Object error) {
  if (error is SyncFailure) return error;
  final message = friendlyError(error);
  if (error is AuthException) {
    return const SyncFailure(
      SyncFailureKind.expired,
      'Your session expired. Please log in again.',
    );
  }
  if (error is PostgrestException) {
    final code = error.code ?? '';
    if (code == 'PGRST301' ||
        code == 'PGRST303' ||
        error.message.toLowerCase().contains('jwt')) {
      return const SyncFailure(
        SyncFailureKind.expired,
        'Your session expired. Please log in again.',
      );
    }
    if (code == '42501' ||
        code == 'P0001' ||
        code.startsWith('22') ||
        code.startsWith('23')) {
      return SyncFailure(SyncFailureKind.rejected, message);
    }
    return SyncFailure(SyncFailureKind.temporary, message);
  }
  if (error is StorageException) {
    final status = error.statusCode;
    if (status == '400' || status == '403' || status == '413') {
      return SyncFailure(SyncFailureKind.rejected, message);
    }
  }
  return SyncFailure(SyncFailureKind.temporary, message);
}

class MaintenanceOffline {
  MaintenanceOffline._(
    this._offline,
    this.userId,
    this._tasks,
    this._notifications,
    this._users,
  );

  static const tasksTable = 'maintenance_tasks';
  static const submissionsTable = 'maintenance_submissions';
  static const notificationsTable = 'maintenance_notifications';
  static const profileTable = 'maintenance_profile';

  static const _tasksSchema = OfflineSchema(
    tasksTable,
    primaryKey: 'task_id',
    columns: {
      'report_id',
      'assigned_to',
      'description',
      'priority',
      'status',
      'due_date',
      'created_at',
      'completed_at',
      'report',
      'latest_submission',
      'previous_status',
    },
  );

  static const _submissionsSchema = OfflineSchema(
    submissionsTable,
    primaryKey: 'task_id',
    columns: {'submission_id', 'details', 'photo_count', 'queued_at'},
  );

  static const _notificationsSchema = OfflineSchema(
    notificationsTable,
    primaryKey: 'notification_id',
    columns: {
      'recipient_id',
      'report_id',
      'type',
      'message',
      'is_read',
      'created_at',
    },
  );

  static const _profileSchema = OfflineSchema(
    profileTable,
    primaryKey: 'user_id',
    columns: {'name', 'email', 'role', 'created_at', 'completed_count'},
  );

  static MaintenanceOffline? current;
  static Future<void>? _closing;

  final OfflineFirst _offline;
  final String userId;
  final TaskService _tasks;
  final NotificationService _notifications;
  final UserService _users;
  final _uuid = const Uuid();
  Future<void>? _closed;

  LocalDatabase get _local => _offline.local;
  SyncManager get _sync => _offline.sync;

  ValueListenable<SyncStatus> get status => _sync.status;
  bool get online => _sync.online;

  static Future<MaintenanceOffline> open({
    required String userId,
    TaskService? taskService,
    NotificationService? notificationService,
    UserService? userService,
  }) async {
    await _closing;
    final local = await OfflineFirst.openLocal('maintenance');
    final OfflineFirst offline;
    try {
      offline = OfflineFirst.attach(
        local,
        RemoteDatabase(
          SupabaseAuthService.url,
          SupabaseAuthService.publishableKey,
        ),
      );
    } catch (_) {
      await local.close();
      rethrow;
    }
    final store = MaintenanceOffline._(
      offline,
      userId,
      taskService ?? TaskService(),
      notificationService ?? NotificationService(),
      userService ?? UserService(),
    );
    try {
      await store._register();
    } catch (_) {
      await offline.close();
      rethrow;
    }
    store._start();
    current = store;
    return store;
  }

  Future<void> _register() async {
    await _offline.registerCustom(
      _tasksSchema,
      SyncJob(tasksTable, pull: _pullTasks),
    );
    await _offline.registerCustom(
      _submissionsSchema,
      SyncJob(
        submissionsTable,
        push: _pushSubmission,
        onFailure: _submissionFailed,
      ),
    );
    await _offline.registerCustom(
      _notificationsSchema,
      SyncJob(notificationsTable, pull: _pullNotifications),
    );
    await _offline.registerCustom(
      _profileSchema,
      SyncJob(profileTable, pull: _pullProfile),
    );
  }

  void _start() {
    _sync.setSession(
      OfflineSession(
        userId,
        accessToken: () =>
            Supabase.instance.client.auth.currentSession?.accessToken ?? '',
        prepare: (force) async {
          if (!force) return;
          final auth = Supabase.instance.client.auth;
          if (auth.currentSession == null) return;
          await auth.refreshSession();
        },
        classify: classifySyncError,
      ),
    );
  }

  Future<void> syncNow() => _sync.syncNow();

  void requestSync() => _sync.changed();

  Future<void> close() => _closed ??= _close();

  Future<void> _close() async {
    if (identical(current, this)) current = null;
    final closing = () async {
      _sync.setSession(null);
      await _offline.close();
    }();
    _closing = closing;
    try {
      await closing;
    } catch (error) {
      logError('OfflineClose', error);
    }
  }

  Future<DateTime?> lastTaskSync() async =>
      (await _local.readSync(userId, tasksTable))?.lastSync.toLocal();

  Future<bool> hasSyncedTasks() async =>
      await _local.readSync(userId, tasksTable) != null;

  Future<bool> hasSyncedNotifications() async =>
      await _local.readSync(userId, notificationsTable) != null;

  Future<Map<String, String?>> _submissionErrors({
    DatabaseExecutor? inTransaction,
    String? taskId,
  }) async {
    final ops = await _local.getPendingOperations(
      userId,
      table: submissionsTable,
      record: taskId,
      inTransaction: inTransaction,
    );
    return {for (final op in ops) op.record: op.error};
  }

  MaintenanceTask _taskFrom(OfflineRecord record, String? error) {
    final task = MaintenanceTask.fromMap(record.data);
    switch (record.state) {
      case OfflineState.pendingCreate:
      case OfflineState.pendingUpdate:
        return task.withSync(TaskSyncState.waiting);
      case OfflineState.failed:
      case OfflineState.conflict:
        return task.withSync(
          TaskSyncState.failed,
          error: error ?? 'Your submission could not be sent.',
        );
      default:
        return task;
    }
  }

  Future<List<MaintenanceTask>> cachedTasks() async {
    final rows = await _local.getAll(userId, tasksTable);
    final errors = await _submissionErrors();
    return [for (final row in rows) _taskFrom(row, errors[row.id])];
  }

  Future<CachedTaskDetail?> cachedTask(String taskId) async {
    final row = await _local.getById(userId, tasksTable, taskId);
    if (row == null || row.deleted) return null;
    final errors = await _submissionErrors(taskId: taskId);
    final pending = await _local.getById(userId, submissionsTable, taskId);
    final latest = row.data['latest_submission'];
    return CachedTaskDetail(
      task: _taskFrom(row, errors[taskId]),
      latestSubmission:
          latest is Map<String, dynamic> ? TaskSubmission.fromMap(latest) : null,
      pendingDetails: pending?.data['details'] as String?,
    );
  }

  Future<String?> cachedTaskIdForReport(String reportId) async {
    final rows = await _local.getAll(userId, tasksTable);
    for (final row in rows) {
      if (row.data['report_id'] == reportId) return row.id;
    }
    return null;
  }

  Future<List<AppNotification>> cachedNotifications() async {
    final rows = await _local.getAll(userId, notificationsTable);
    return rows.map((row) => AppNotification.fromMap(row.data)).toList()
      ..sort(
        (a, b) => (b.createdAt ?? DateTime(0)).compareTo(
          a.createdAt ?? DateTime(0),
        ),
      );
  }

  Future<CachedProfile?> cachedProfile() async {
    final row = await _local.getById(userId, profileTable, userId);
    if (row == null) return null;
    return CachedProfile(
      profile: UserProfile.fromMap(row.data),
      completedCount: (row.data['completed_count'] as num?)?.toInt() ?? 0,
    );
  }

  Future<void> queueSubmission({
    required MaintenanceTask task,
    required String details,
    required List<PendingPhoto> photos,
  }) async {
    final submissionId = _uuid.v4();
    final now = DateTime.now().toUtc();
    await _local.transaction((txn) async {
      final existing = await _local.getPendingOperations(
        userId,
        table: submissionsTable,
        record: task.id,
        inTransaction: txn,
      );
      if (existing.isNotEmpty) {
        throw const AppException(
          'This task already has work waiting to be sent.',
        );
      }
      await _local.put(
        txn,
        userId,
        submissionsTable,
        OfflineRecord(
          id: task.id,
          data: {
            'task_id': task.id,
            'submission_id': submissionId,
            'details': details,
            'photo_count': photos.length,
            'queued_at': now.toIso8601String(),
          },
          state: OfflineState.pendingCreate,
          updatedAt: now,
        ),
      );
      final cached = await _local.getById(
        userId,
        tasksTable,
        task.id,
        inTransaction: txn,
      );
      if (cached != null) {
        await _local.put(
          txn,
          userId,
          tasksTable,
          OfflineRecord(
            id: cached.id,
            data: {
              ...cached.data,
              'previous_status': cached.data['status'],
              'status': TaskStatus.pendingReview,
            },
            state: OfflineState.pendingUpdate,
            updatedAt: now,
            lastSyncedAt: cached.lastSyncedAt,
            version: cached.version,
          ),
        );
      }
      await _local.enqueueOperation(
        txn,
        QueuedWrite(
          id: submissionId,
          account: userId,
          table: submissionsTable,
          record: task.id,
          kind: OfflineWrite.create.name,
          payload: {
            'task_id': task.id,
            'submission_id': submissionId,
            'details': details,
            'photos': [
              for (final photo in photos)
                {
                  'data': base64Encode(photo.bytes),
                  'name': photo.name,
                  'mime': photo.mimeType,
                },
            ],
          },
          createdAt: now,
        ),
      );
    });
    _sync.changed();
  }

  Future<void> retrySubmission(String taskId) async {
    await _local.transaction((txn) async {
      final ops = await _local.getPendingOperations(
        userId,
        table: submissionsTable,
        record: taskId,
        inTransaction: txn,
      );
      for (final op in ops) {
        await _local.retryOperation(txn, op);
      }
      await _setState(txn, submissionsTable, taskId, OfflineState.pendingCreate);
      await _setState(txn, tasksTable, taskId, OfflineState.pendingUpdate);
    });
    _sync.changed();
  }

  Future<void> discardSubmission(String taskId) async {
    await _local.transaction((txn) async {
      final ops = await _local.getPendingOperations(
        userId,
        table: submissionsTable,
        record: taskId,
        inTransaction: txn,
      );
      for (final op in ops) {
        await _local.markOperationSynced(txn, op);
      }
      await _local.delete(txn, userId, submissionsTable, taskId);
      final task = await _local.getById(
        userId,
        tasksTable,
        taskId,
        inTransaction: txn,
      );
      if (task == null) return;
      final data = {...task.data};
      final previous = data.remove('previous_status');
      if (previous != null) data['status'] = previous;
      await _local.put(
        txn,
        userId,
        tasksTable,
        OfflineRecord(
          id: task.id,
          data: data,
          state: OfflineState.synced,
          updatedAt: DateTime.now().toUtc(),
          lastSyncedAt: task.lastSyncedAt,
          version: task.version,
        ),
      );
    });
    _sync.changed();
  }

  Future<void> markClaimed(String taskId) async {
    await _local.transaction((txn) async {
      final row = await _local.getById(
        userId,
        tasksTable,
        taskId,
        inTransaction: txn,
      );
      if (row == null) return;
      await _local.put(
        txn,
        userId,
        tasksTable,
        OfflineRecord(
          id: row.id,
          data: {
            ...row.data,
            'assigned_to': userId,
            'status': TaskStatus.assigned,
          },
          state: OfflineState.synced,
          updatedAt: DateTime.now().toUtc(),
          lastSyncedAt: row.lastSyncedAt,
          version: row.version,
        ),
      );
    });
    _sync.changed();
  }

  Future<void> markNotificationRead(String notificationId) async {
    await _local.transaction((txn) async {
      final row = await _local.getById(
        userId,
        notificationsTable,
        notificationId,
        inTransaction: txn,
      );
      if (row == null) return;
      await _local.put(
        txn,
        userId,
        notificationsTable,
        OfflineRecord(
          id: row.id,
          data: {...row.data, 'is_read': true},
          state: OfflineState.synced,
          updatedAt: DateTime.now().toUtc(),
          lastSyncedAt: row.lastSyncedAt,
        ),
      );
    });
    _sync.changed(synchronize: false);
  }

  Future<void> _setState(
    Transaction txn,
    String table,
    String id,
    OfflineState state,
  ) async {
    final row = await _local.getById(userId, table, id, inTransaction: txn);
    if (row == null) return;
    await _local.put(
      txn,
      userId,
      table,
      OfflineRecord(
        id: row.id,
        data: row.data,
        state: state,
        updatedAt: row.updatedAt,
        lastSyncedAt: row.lastSyncedAt,
        version: row.version,
      ),
    );
  }

  void _ensureCurrent(SyncContext context) {
    if (!context.isCurrent()) {
      throw const SyncFailure(
        SyncFailureKind.expired,
        'The active account changed.',
      );
    }
  }

  static String _extension(String? name) {
    final dot = name?.lastIndexOf('.') ?? -1;
    if (name == null || dot == -1 || dot == name.length - 1) return 'jpg';
    return name.substring(dot + 1).toLowerCase();
  }

  Future<Future<void> Function(Transaction)> _pushSubmission(
    SyncContext context,
    QueuedWrite op,
  ) async {
    final payload = op.payload;
    final taskId = payload['task_id'] as String;
    final submissionId = payload['submission_id'] as String;
    final details = payload['details'] as String;
    final photos = (payload['photos'] as List).cast<Map<String, dynamic>>();

    final paths = <String>[];
    for (var i = 0; i < photos.length; i++) {
      _ensureCurrent(context);
      final photo = photos[i];
      paths.add(
        await _tasks.uploadCompletionPhotoAt(
          path: '$taskId/${submissionId}_$i.${_extension(photo['name'] as String?)}',
          bytes: base64Decode(photo['data'] as String),
          contentType: photo['mime'] as String?,
        ),
      );
    }

    _ensureCurrent(context);
    await _tasks.submitCompletionOnce(
      submissionId: submissionId,
      taskId: taskId,
      userId: context.account,
      details: details,
      photoPaths: paths,
    );

    _ensureCurrent(context);
    final row = await _tasks.fetchTaskRow(taskId);
    final now = DateTime.now().toUtc();

    return (txn) async {
      await _local.delete(txn, op.account, submissionsTable, taskId);
      if (row == null) {
        await _local.delete(txn, op.account, tasksTable, taskId);
        return;
      }
      await _local.put(
        txn,
        op.account,
        tasksTable,
        OfflineRecord(
          id: taskId,
          data: {
            ...row,
            'latest_submission': {
              'submission_id': submissionId,
              'task_id': taskId,
              'details': details,
              'photo_url': paths,
              'submitted_at': now.toIso8601String(),
              'status': SubmissionStatus.pending,
            },
          },
          state: OfflineState.synced,
          updatedAt: now,
          lastSyncedAt: now,
        ),
      );
    };
  }

  Future<void> _submissionFailed(
    Transaction txn,
    QueuedWrite op,
    SyncFailure failure,
  ) async {
    for (final table in [submissionsTable, tasksTable]) {
      final row = await _local.getById(
        op.account,
        table,
        op.record,
        inTransaction: txn,
      );
      if (row == null) continue;
      await _local.put(
        txn,
        op.account,
        table,
        OfflineRecord(
          id: row.id,
          data: row.data,
          state: OfflineState.failed,
          updatedAt: row.updatedAt,
          lastSyncedAt: row.lastSyncedAt,
          version: row.version,
        ),
      );
    }
  }

  Future<void> _pullTasks(SyncContext context) async {
    final rows = await _tasks.fetchWorkerTaskRows(context.account);
    final submissions = await _tasks.fetchLatestSubmissionRows(context.account);
    if (!context.isCurrent()) return;
    final account = context.account;
    final now = DateTime.now().toUtc();
    await _local.transaction((txn) async {
      if (!context.isCurrent()) return;
      final pending = await _local.getPendingOperations(
        account,
        table: submissionsTable,
        inTransaction: txn,
      );
      final protectedIds = {for (final op in pending) op.record};
      final cached = await _local.getAll(
        account,
        tasksTable,
        inTransaction: txn,
        includeDeleted: true,
      );
      final incoming = <String>{};
      for (final row in rows) {
        final id = row['task_id'] as String;
        incoming.add(id);
        if (protectedIds.contains(id)) continue;
        await _local.put(
          txn,
          account,
          tasksTable,
          OfflineRecord(
            id: id,
            data: {...row, 'latest_submission': submissions[id]},
            state: OfflineState.synced,
            updatedAt: now,
            lastSyncedAt: now,
          ),
        );
      }
      for (final row in cached) {
        if (incoming.contains(row.id) || protectedIds.contains(row.id)) {
          continue;
        }
        await _local.delete(txn, account, tasksTable, row.id);
      }
      await _local.saveSync(txn, account, tasksTable, now);
    });
  }

  Future<void> _pullNotifications(SyncContext context) async {
    final rows = await _notifications.fetchNotificationRows(context.account);
    if (!context.isCurrent()) return;
    final account = context.account;
    final now = DateTime.now().toUtc();
    await _local.transaction((txn) async {
      if (!context.isCurrent()) return;
      final cached = await _local.getAll(
        account,
        notificationsTable,
        inTransaction: txn,
        includeDeleted: true,
      );
      final incoming = <String>{};
      for (final row in rows) {
        final id = row['notification_id'] as String;
        incoming.add(id);
        await _local.put(
          txn,
          account,
          notificationsTable,
          OfflineRecord(
            id: id,
            data: row,
            state: OfflineState.synced,
            updatedAt: now,
            lastSyncedAt: now,
          ),
        );
      }
      for (final row in cached) {
        if (!incoming.contains(row.id)) {
          await _local.delete(txn, account, notificationsTable, row.id);
        }
      }
      await _local.saveSync(txn, account, notificationsTable, now);
    });
  }

  Future<void> _pullProfile(SyncContext context) async {
    final row = await _users.fetchProfileRow(context.account);
    final completed = await _users.countCompletedTasks(context.account);
    if (!context.isCurrent()) return;
    final now = DateTime.now().toUtc();
    await _local.transaction((txn) async {
      if (!context.isCurrent()) return;
      await _local.put(
        txn,
        context.account,
        profileTable,
        OfflineRecord(
          id: context.account,
          data: {...row, 'completed_count': completed},
          state: OfflineState.synced,
          updatedAt: now,
          lastSyncedAt: now,
        ),
      );
      await _local.saveSync(txn, context.account, profileTable, now);
    });
  }
}
