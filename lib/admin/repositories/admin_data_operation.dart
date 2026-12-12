import 'dart:async';
import 'package:sqflite_common/sqlite_api.dart';
import 'package:uuid/uuid.dart';
import '../../shared/data_management/offline_first.dart';
import '../../shared/models/app_user.dart';
import '../models/category.dart';
import '../models/report.dart';
import '../models/task.dart';
import '../models/task_submission.dart';
import '../models/venue.dart';
import 'admin_session.dart';

typedef ImportResult = ({int created, List<String> skipped});

abstract final class AdminDataOperation {
  static const _ids = Uuid();

  static LocalDatabase get _local => AdminSession.offline.local;

  static DateTime _now() => DateTime.now().toUtc();

  static Future<ImportResult> importUsers(List<AppUser> users) async {
    if (users.isEmpty) return (created: 0, skipped: <String>[]);
    final res =
        await AdminSession.direct.rpc('import_accounts', {
              'rows': [
                for (final u in users)
                  {'user_id': u.userId, 'name': u.name, 'role': u.role.name},
              ],
            }, token: AdminSession.token)
            as Map<String, dynamic>;
    AdminSession.changes.value++;
    AdminSession.syncSoon();
    return (
      created: res['created'] as int,
      skipped: List<String>.from(res['skipped'] as List),
    );
  }

  static Future<void> rejectReport(String reportId, String reason) => _queue(
    'reportReject',
    'admin_reports',
    reportId,
    {'report_id': reportId, 'reason': reason},
    (txn, account) => _write(txn, account, 'admin_reports', reportId, {
      'status': ReportStatus.invalid.value,
      'rejection_reason': reason,
    }),
  );

  static Future<void> createTask(Task task) {
    final now = _now();
    final data = {
      ...task.toMap(),
      'status':
          (task.assignedTo == null ? TaskStatus.open : TaskStatus.assigned)
              .value,
      'created_at': now.toIso8601String(),
    };
    return _queue('create', 'admin_tasks', task.id, data, (txn, account) async {
      await _write(
        txn,
        account,
        'admin_tasks',
        task.id,
        data,
        state: OfflineState.pendingCreate,
      );
      await _write(txn, account, 'admin_reports', task.reportId, {
        'status': ReportStatus.inProgress.value,
        'reviewed_by': task.createdBy,
      });
    });
  }

  static Future<void> approveTask(String taskId) => _queue(
    'taskApprove',
    'admin_tasks',
    taskId,
    {'task_id': taskId},
    (txn, account) async {
      final now = _now().toIso8601String();
      final task = await _local.getById(
        account,
        'admin_tasks',
        taskId,
        inTransaction: txn,
      );
      await _write(txn, account, 'admin_tasks', taskId, {
        'status': TaskStatus.completed.value,
        'completed_at': now,
      });
      await _reviewSubmissions(txn, account, taskId, {
        'status': SubmissionStatus.approved.name,
        'reviewed_at': now,
      });
      final reportId = task?.data['report_id'] as String?;
      if (reportId != null) {
        await _write(txn, account, 'admin_reports', reportId, {
          'status': ReportStatus.resolved.value,
        });
      }
    },
  );

  static Future<void> rejectTask(String taskId, String reason) => _queue(
    'taskReject',
    'admin_tasks',
    taskId,
    {'task_id': taskId, 'reason': reason},
    (txn, account) async {
      await _write(txn, account, 'admin_tasks', taskId, {
        'status': TaskStatus.rework.value,
      });
      await _reviewSubmissions(txn, account, taskId, {
        'status': SubmissionStatus.rejected.name,
        'rejection_reason': reason,
        'reviewed_at': _now().toIso8601String(),
      });
    },
  );

  static Future<void> saveCategory(
    ReportCategory category, {
    required bool isNew,
  }) => _queue(
    isNew ? 'create' : 'categoryUpdate',
    'admin_categories',
    category.id,
    category.toMap(),
    (txn, account) => _write(
      txn,
      account,
      'admin_categories',
      category.id,
      category.toMap(),
      state: isNew ? OfflineState.pendingCreate : OfflineState.pendingUpdate,
    ),
  );

  static Future<void> deleteCategory(String id) => _queue(
    'categoryDelete',
    'admin_categories',
    id,
    {'category_id': id},
    (txn, account) => _write(
      txn,
      account,
      'admin_categories',
      id,
      const {},
      state: OfflineState.pendingDelete,
      deleted: true,
    ),
  );

  static Future<void> saveVenue(Venue venue, {required bool isNew}) => _queue(
    isNew ? 'create' : 'venueUpdate',
    'admin_venues',
    venue.id,
    venue.toMap(),
    (txn, account) => _write(
      txn,
      account,
      'admin_venues',
      venue.id,
      venue.toMap(),
      state: isNew ? OfflineState.pendingCreate : OfflineState.pendingUpdate,
    ),
  );

  static Future<void> deleteVenue(String id) => _queue(
    'venueDelete',
    'admin_venues',
    id,
    {'venue_id': id},
    (txn, account) => _write(
      txn,
      account,
      'admin_venues',
      id,
      const {},
      state: OfflineState.pendingDelete,
      deleted: true,
    ),
  );

  static Future<Future<void> Function(Transaction)> push(
    SyncContext context,
    QueuedWrite op,
  ) async {
    final p = op.payload;
    final remote = AdminSession.offline.remote;
    final token = context.token;
    Future<Object?> call(String name, OfflineData args) =>
        remote.rpc(name, args, token: token);
    final kind = op.kind == 'create' ? 'create:${op.table}' : op.kind;
    switch (kind) {
      case 'reportReject':
        await call('reject_report', {
          'p_report_id': p['report_id'],
          'p_reason': p['reason'],
        });
      case 'create:admin_tasks':
        await call('create_task_from_report', {
          'p_task_id': p['task_id'],
          'p_report_id': p['report_id'],
          'p_created_by': p['created_by'],
          'p_assigned_to': p['assigned_to'],
          'p_description': p['description'],
          'p_priority': p['priority'],
          'p_due_date': p['due_date'],
        });
      case 'taskApprove':
        await call('approve_task', {'p_task_id': p['task_id']});
      case 'taskReject':
        await call('reject_task', {
          'p_task_id': p['task_id'],
          'p_reason': p['reason'],
        });
      case 'create:admin_categories':
        await remote.upsert(
          'categories',
          p,
          token: token,
          returning: {'category_id'},
          conflictOn: 'category_id',
        );
      case 'categoryUpdate':
        await remote.update(
          'categories',
          p,
          token: token,
          returning: {'category_id'},
          equals: {'category_id': op.record},
        );
      case 'categoryDelete':
        await remote.delete(
          'categories',
          token: token,
          returning: {'category_id'},
          equals: {'category_id': op.record},
        );
      case 'create:admin_venues':
        await remote.upsert(
          'venues',
          p,
          token: token,
          returning: {'venue_id'},
          conflictOn: 'venue_id',
        );
      case 'venueUpdate':
        await remote.update(
          'venues',
          p,
          token: token,
          returning: {'venue_id'},
          equals: {'venue_id': op.record},
        );
      case 'venueDelete':
        await remote.delete(
          'venues',
          token: token,
          returning: {'venue_id'},
          equals: {'venue_id': op.record},
        );
      default:
        throw const SyncFailure(
          SyncFailureKind.rejected,
          'This change is no longer supported.',
        );
    }
    return (txn) async {};
  }

  static Future<void> retry(QueuedWrite op) async {
    await _local.transaction((txn) => _local.retryOperation(txn, op));
    AdminSession.syncSoon();
  }

  static Future<void> discard(QueuedWrite op) async {
    await _local.transaction((txn) async {
      await _local.markOperationSynced(txn, op);
      if (op.kind == 'create') {
        await _local.delete(txn, op.account, op.table, op.record);
      }
    });
    AdminSession.changes.value++;
    AdminSession.syncSoon();
  }

  static Future<void> _queue(
    String kind,
    String table,
    String record,
    OfflineData payload,
    Future<void> Function(Transaction txn, String account) optimistic,
  ) async {
    final sync = AdminSession.offline.sync;
    final account =
        sync.account ??
        (throw const SyncFailure(SyncFailureKind.expired, 'Sign in again.'));
    await _local.transaction((txn) async {
      final pending = await _local.getPendingOperations(
        account,
        table: table,
        record: record,
        inTransaction: txn,
      );
      if (pending.any((op) => op.error != null)) {
        throw const SyncFailure(
          SyncFailureKind.conflict,
          'Retry or discard the failed change first.',
        );
      }
      await optimistic(txn, account);
      await _local.enqueueOperation(
        txn,
        QueuedWrite(
          id: _ids.v4(),
          account: account,
          table: table,
          record: record,
          kind: kind,
          payload: payload,
          createdAt: _now(),
        ),
      );
    });
    AdminSession.changes.value++;
    sync.changed();
  }

  static Future<void> _write(
    Transaction txn,
    String account,
    String table,
    String id,
    OfflineData changes, {
    OfflineState state = OfflineState.pendingUpdate,
    bool deleted = false,
  }) async {
    final row = await _local.getById(account, table, id, inTransaction: txn);
    if (row == null && state != OfflineState.pendingCreate) return;
    await _local.put(
      txn,
      account,
      table,
      OfflineRecord(
        id: id,
        data: {...?row?.data, ...changes},
        state: state,
        updatedAt: _now(),
        lastSyncedAt: row?.lastSyncedAt,
        version: row?.version,
        deleted: deleted,
      ),
    );
  }

  static Future<void> _reviewSubmissions(
    Transaction txn,
    String account,
    String taskId,
    OfflineData changes,
  ) async {
    final rows = await _local.getAll(
      account,
      'admin_task_submissions',
      inTransaction: txn,
    );
    for (final row in rows) {
      if (row.data['task_id'] == taskId &&
          row.data['status'] == SubmissionStatus.pending.name) {
        await _write(txn, account, 'admin_task_submissions', row.id, changes);
      }
    }
  }
}
