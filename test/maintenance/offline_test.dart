import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:campus_care_app/shared/data_management/offline_first.dart';
import 'package:campus_care_app/maintenance/models/maintenance_task.dart';
import 'package:campus_care_app/maintenance/models/task_detail.dart';
import 'package:campus_care_app/maintenance/repositories/maintenance_offline.dart';

MaintenanceTask _task(String status, {String? assignedTo = 'me'}) {
  return MaintenanceTask(
    id: 'task-1',
    reportId: '',
    title: 'Fix fan',
    venueName: '',
    categoryName: '',
    instructions: '',
    priority: 'medium',
    status: status,
    assignedTo: assignedTo,
  );
}

void main() {
  group('sync state on tasks', () {
    test('synced tasks have no label', () {
      expect(_task(TaskStatus.assigned).syncLabel, isNull);
    });

    test('waiting and failed tasks are labelled', () {
      final waiting = _task(TaskStatus.pendingReview)
          .withSync(TaskSyncState.waiting);
      final failed = _task(TaskStatus.pendingReview)
          .withSync(TaskSyncState.failed, error: 'Rejected');
      expect(waiting.syncLabel, 'Waiting to sync');
      expect(failed.syncLabel, 'Not sent');
      expect(failed.syncError, 'Rejected');
      expect(failed.title, 'Fix fan');
    });

    test('detail actions follow the sync state first', () {
      final waiting = TaskDetail(
        task: _task(TaskStatus.pendingReview).withSync(TaskSyncState.waiting),
      );
      final failed = TaskDetail(
        task: _task(TaskStatus.pendingReview).withSync(TaskSyncState.failed),
      );
      expect(waiting.actionFor('me'), TaskAction.waitingToSync);
      expect(failed.actionFor('me'), TaskAction.notSent);
      expect(
        TaskDetail(task: _task(TaskStatus.assigned)).actionFor('me'),
        TaskAction.submit,
      );
    });
  });

  group('sync error classification', () {
    test('network problems are retried later', () {
      expect(
        classifySyncError(Exception('SocketException: Failed host lookup'))
            ?.kind,
        SyncFailureKind.temporary,
      );
      expect(
        classifySyncError(TimeoutException('slow'))?.kind,
        SyncFailureKind.temporary,
      );
    });

    test('permission and business rule errors need the worker', () {
      expect(
        classifySyncError(
          PostgrestException(message: 'denied', code: '42501'),
        )?.kind,
        SyncFailureKind.rejected,
      );
      expect(
        classifySyncError(
          PostgrestException(
            message: 'This task cannot be submitted right now',
            code: 'P0001',
          ),
        )?.kind,
        SyncFailureKind.rejected,
      );
    });

    test('an expired login asks the worker to sign in again', () {
      expect(
        classifySyncError(
          PostgrestException(message: 'JWT expired', code: 'PGRST301'),
        )?.kind,
        SyncFailureKind.expired,
      );
    });

    test('framework failures pass through unchanged', () {
      const failure = SyncFailure(SyncFailureKind.conflict, 'Conflict');
      expect(classifySyncError(failure), same(failure));
    });
  });
}
