import 'dart:async';
import 'dart:io';

import 'package:campus_care_app/admin/models/report.dart';
import 'package:campus_care_app/admin/models/task.dart';
import 'package:campus_care_app/admin/repositories/admin_data_operation.dart';
import 'package:campus_care_app/admin/repositories/admin_data_entity.dart';
import 'package:campus_care_app/admin/repositories/admin_session.dart';
import 'package:campus_care_app/shared/data_management/local_record_codec.dart';
import 'package:campus_care_app/shared/data_management/offline_first.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late OfflineFirst offline;
  late StreamController<bool> network;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('admin-queue-');
    network = StreamController<bool>();
    offline = OfflineFirst.attach(
      LocalDatabase(
        await openOfflineSqlite('admin', directoryPath: directory.path),
        LocalRecordCodec(LocalRecordCodec.randomBytes(32)),
      ),
      RemoteDatabase('https://example.invalid', 'sb_publishable_test'),
      connectivity: network.stream,
    );
    await AdminSession.use(offline);
    network.add(false);
    offline.sync.setSession(OfflineSession('admin1', accessToken: () => 't'));
    await offline.local.transaction((txn) async {
      await offline.local.put(
        txn,
        'admin1',
        'admin_reports',
        OfflineRecord(
          id: 'r1',
          data: {
            'report_id': 'r1',
            'reporter_id': 'u1',
            'category_id': 'c1',
            'venue_id': 'v1',
            'title': 'Broken fan',
            'status': ReportStatus.pending.value,
            'created_at': '2026-01-01T00:00:00Z',
          },
          state: OfflineState.synced,
          updatedAt: DateTime.now(),
        ),
      );
    });
  });

  tearDown(() async {
    await AdminSession.stop();
    await network.close();
    await directory.delete(recursive: true);
  });

  Future<List<QueuedWrite>> pending() =>
      offline.local.getPendingOperations('admin1');

  test(
    'writes patch the local row, queue a command and can be discarded',
    () async {
      await AdminDataOperation.rejectReport('r1', 'duplicate');
      final report = await AdminDataEntity.report('r1');
      expect(report.status, ReportStatus.invalid);
      expect(report.rejectionReason, 'duplicate');
      final queued = await pending();
      expect(queued.map((op) => op.kind), ['reportReject']);

      await AdminDataOperation.createTask(
        Task(
          id: 't1',
          reportId: 'r1',
          createdBy: 'admin1',
          dueDate: DateTime(2026, 2, 1),
        ),
      );
      expect((await AdminDataEntity.task('t1')).status, TaskStatus.open);
      expect(
        (await AdminDataEntity.report('r1')).status,
        ReportStatus.inProgress,
      );
      expect((await pending()).length, 2);

      final create = (await pending()).firstWhere((op) => op.kind == 'create');
      await AdminDataOperation.discard(create);
      expect((await pending()).length, 1);
      expect(await AdminDataEntity.taskCount(), 0);
    },
  );
}
