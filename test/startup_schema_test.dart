import 'dart:io';

import 'package:campus_care_app/shared/data_management/reporter_startup.dart';
import 'package:campus_care_app/shared/data_management/offline_first.dart';
import 'package:campus_care_app/reporter/database/reporter_local_store.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'launcher creates the team SQLite database and restores a draft on restart',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'campuscare-startup-',
      );
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getApplicationSupportDirectory');
        return directory.path;
      });
      FlutterSecureStorage.setMockInitialValues({});
      addTearDown(() async {
        messenger.setMockMethodCallHandler(channel, null);
        await directory.delete(recursive: true);
      });

      final first = await initializeReporter();
      try {
        expect(first.directTables, isTrue);
        final offline = OfflineFirst.instance;
        final namespace = ReporterLocalStore.namespace(
          offline.remote.project,
          legacy: false,
          directTables: true,
        );
        expect(
          File('${directory.path}/campuscare-$namespace.sqlite').existsSync(),
          isTrue,
        );
        expect(
          await offline.local.getAll('test-account', 'reporter_reports'),
          isEmpty,
        );
        expect(
          await offline.local.getAll('test-account', 'reporter_photos'),
          isEmpty,
        );
        final local = ReporterLocalStore.shared(
          offline.local,
        ).forAccount('test-account');
        await local.saveDraft({
          'id': 'test-draft',
          'title': 'Check the campus map',
        });
      } finally {
        await first.close();
      }

      final restarted = await initializeReporter();
      try {
        final local = ReporterLocalStore.shared(
          OfflineFirst.instance.local,
        ).forAccount('test-account');
        expect(
          await local.draft(),
          containsPair('title', 'Check the campus map'),
        );
        expect(await restarted.restore(), isNull);
      } finally {
        await restarted.close();
      }
    },
  );

  test('team startup defaults to the existing direct-table cache', () {
    final team = Uri.parse('https://gxuddxxqlkqkujnatpqi.supabase.co/');
    expect(useDirectSharedSchema(team, legacy: false), isTrue);
    expect(useDirectSharedSchema(team, legacy: true), isFalse);
    expect(
      useDirectSharedSchema(team, legacy: false, override: false),
      isFalse,
    );
    final staging = Uri.parse('https://staging.example.invalid');
    expect(useDirectSharedSchema(staging, legacy: false), isFalse);
    expect(
      useDirectSharedSchema(staging, legacy: false, override: true),
      isTrue,
    );
  });
}
