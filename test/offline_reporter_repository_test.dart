import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:campus_care_app/reporter/database/local_database.dart';
import 'package:campus_care_app/reporter/database/local_record_codec.dart';
import 'package:campus_care_app/reporter/database/reporter_local_store.dart';
import 'package:campus_care_app/reporter/database/reporter_session_store.dart';
import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/reporter/models/pending_operation.dart';
import 'package:campus_care_app/reporter/models/reporter_campus_map.dart';
import 'package:campus_care_app/reporter/views/reporter_home.dart';
import 'package:campus_care_app/reporter/widgets/reporter_design.dart';
import 'package:campus_care_app/reporter/repositories/offline_reporter_repository.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
import 'package:campus_care_app/reporter/services/supabase_reporter_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const _photo =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVQIHWP4DwABAgEAHZsowQAAAABJRU5ErkJggg==';

ReportDraft _draft(String id, {List<String> photos = const []}) => ReportDraft(
  id: id,
  locationId: 'venue-A',
  category: reportCategories.first,
  venue: 'Block A · Ground · A101 · Main Campus',
  title: 'Broken lamp',
  details: 'The entrance light is out.',
  point: const LatLng(3.217, 101.731),
  photos: photos,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory directory;
  late LocalRecordCodec codec;
  late _TestSupabase server;
  late _TestSessions sessions;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('campuscare-db-test');
    codec = LocalRecordCodec(LocalRecordCodec.randomBytes(32));
    server = _TestSupabase();
    sessions = _TestSessions();
  });

  tearDown(() async => directory.delete(recursive: true));

  Future<
    ({OfflineReporterRepository repository, StreamController<bool> network})
  >
  open({bool online = true, bool normalized = false}) async {
    final file = await openReporterDatabase(
      'test',
      directoryPath: directory.path,
    );
    final local = ReporterLocalStore(file, codec);
    final network = StreamController<bool>();
    final repository = OfflineReporterRepository(
      SharedReporterRepository(
        'https://example.invalid',
        'sb_publishable_test',
        client: MockClient(server.request),
        normalized: normalized,
      ),
      local,
      sessions,
      network.stream,
    );
    network.add(online);
    await Future<void>.delayed(Duration.zero);
    return (repository: repository, network: network);
  }

  Future<void> whenReady(
    OfflineReporterRepository repo,
    bool Function(ReporterSyncStatus) predicate,
  ) async {
    if (predicate(repo.syncStatus.value)) return;
    final done = Completer<void>();
    void watch() {
      if (predicate(repo.syncStatus.value) && !done.isCompleted) {
        done.complete();
      }
    }

    repo.syncStatus.addListener(watch);
    try {
      await done.future.timeout(const Duration(seconds: 5));
    } finally {
      repo.syncStatus.removeListener(watch);
    }
  }

  test(
    'v1 encrypted rows migrate transactionally without replaying failed work',
    () async {
      final old = await databaseFactoryFfi.openDatabase(
        '${directory.path}/campuscare-test.sqlite',
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) => db.execute(
            'CREATE TABLE local_records (store_name TEXT NOT NULL, record_id TEXT NOT NULL, '
            'payload TEXT NOT NULL, PRIMARY KEY (store_name, record_id)) WITHOUT ROWID',
          ),
        ),
      );
      final saved = _draft('resolved');
      final pending = PendingOperation.report(
        _draft('pending', photos: [_photo]),
      );
      final feedback = PendingOperation.feedback('resolved', (
        rating: 4,
        comment: 'Legacy feedback',
      ));
      final report = _remoteReport(saved, status: ReportStatus.resolved);
      for (final (store, id, data) in <(String, String, Object)>[
        ('reports-A', 'resolved', report),
        ('photos-A', 'resolved', [_photo]),
        ('catalog-A', 'draft', {'id': 'different', 'details': 'Legacy draft'}),
        ('queue-A', pending.key, pending.toJson()),
        (
          'queue-A',
          feedback.key,
          {...feedback.toJson(), 'error': 'Requires review'},
        ),
      ]) {
        await old.insert('local_records', {
          'store_name': store,
          'record_id': id,
          'payload': codec.encode('$store/$id', data),
        });
      }
      await old.close();
      final first = await open(online: false);
      try {
        await first.repository.signIn(
          email: 'a@example.invalid',
          password: 'password',
        );
        await whenReady(
          first.repository,
          (status) => status.pending.length == 2,
        );
        expect(
          first.repository.syncStatus.value.pending.last.error,
          'Requires review',
        );
        final reports = await first.repository.reports();
        expect(
          reports.map((row) => row.draft.id),
          containsAll(['resolved', 'pending']),
        );
        expect(
          await first.repository.photosFor(
            reports.singleWhere((row) => row.draft.id == 'resolved'),
          ),
          [_photo],
        );
        expect((await first.repository.draft())?['details'], 'Legacy draft');
      } finally {
        await first.repository.close();
        await first.network.close();
      }
      final second = await open(online: false);
      try {
        expect((await second.repository.restore())?.id, 'A');
        await whenReady(
          second.repository,
          (status) => status.pending.length == 2,
        );
        expect(server.reportPostCount, 0);
      } finally {
        await second.repository.close();
        await second.network.close();
      }
      final upgraded = await openReporterDatabase(
        'test',
        directoryPath: directory.path,
      );
      expect(await upgraded.getVersion(), 2);
      expect(
        await upgraded.query(
          'local_records',
          where: 'store_name = ?',
          whereArgs: ['queue-A'],
        ),
        isEmpty,
      );
      final rows = await upgraded.query('ofs_queue');
      expect(rows, hasLength(2));
      expect(rows.first['payload'], isNot(contains(_photo)));
      await upgraded.close();
    },
  );

  testWidgets(
    'Reporter synchronization sheet shows offline, progress and last sync',
    (tester) async {
      final repo = _SyncScreenRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: reporterTheme(),
          home: ReporterHome(
            repository: repo,
            reporter: repo.account.value!,
            onSignOut: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Offline · Showing saved data'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sync now'));
      await tester.pump();
      expect(
        find.text('You are offline. Your changes are saved on this device.'),
        findsOneWidget,
      );

      repo.setStatus(online: true);
      await tester.pump();
      await tester.tap(find.text('Sync now'));
      await tester.pump();
      expect(repo.manualRequests, 2);
      expect(find.text('Syncing…'), findsWidgets);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Syncing…'))
            .onPressed,
        isNull,
      );

      repo.completeSync();
      await tester.pumpAndSettle();
      expect(find.textContaining('Last synced'), findsOneWidget);
      expect(find.text('No queued changes'), findsOneWidget);

      repo.setStatus(
        online: true,
        queued: [PendingOperation.report(_draft('failed'))],
      );
      await tester.pumpAndSettle();
      expect(find.text('Waiting to sync'), findsOneWidget);
      final failure = PendingOperation.report(_draft('failed'));
      repo.setStatus(
        online: true,
        queued: [
          PendingOperation(
            kind: failure.kind,
            reportId: failure.reportId,
            createdAt: failure.createdAt,
            payload: failure.payload,
            error: 'The server rejected this report.',
          ),
        ],
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this local change?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.syncStatus.value.pending, hasLength(1));
      await tester.pumpWidget(const SizedBox.shrink());
      repo.account.dispose();
      repo.syncStatus.dispose();
    },
  );

  test('shared backend uses canonical category and venue IDs', () async {
    final client = await open(normalized: true);
    final repo = client.repository;
    try {
      await repo.signIn(email: 'a@example.invalid', password: 'password');
      await whenReady(repo, (status) => status.lastSync != null);
      expect(await repo.categories(), {'electrical-id': 'Electrical'});
      final venue = (await repo.assignedLocations()).single;
      await repo.submit(
        ReportDraft(
          id: 'normalized-report',
          locationId: venue.id,
          categoryId: 'electrical-id',
          category: 'Electrical',
          venue: venue.label,
          point: venue.point,
          title: 'Broken lamp',
          details: 'The entrance light is out.',
        ),
      );
      await whenReady(
        repo,
        (status) =>
            !status.syncing && server.rows.containsKey('normalized-report'),
      );
      expect((await repo.reports()).single.draft.id, 'normalized-report');
      expect(
        server.normalizedRequest,
        containsPair('category_id', 'electrical-id'),
      );
      expect(server.normalizedRequest, isNot(contains('reporter_id')));
      expect(server.normalizedRequest, isNot(contains('latitude')));
    } finally {
      await repo.close();
      await client.network.close();
    }
  });

  test(
    'registration, login and refresh rotate persisted session tokens',
    () async {
      final client = await open();
      final repo = client.repository;
      try {
        await repo.register('a@example.invalid', 'password');
        expect(server.registrationEmail, 'a@example.invalid');
        await repo.signIn(email: 'a@example.invalid', password: 'password');
        await whenReady(repo, (status) => status.lastSync != null);
        expect(sessions.saved!.reporter.id, 'A');
        expect(sessions.saved!.refreshToken, 'refresh-A');
      } finally {
        await repo.close();
        await client.network.close();
      }
      final saved = sessions.saved!;
      sessions.saved = SupabaseReporterSession(
        saved.reporter,
        saved.accessToken,
        saved.refreshToken,
        DateTime.now().subtract(const Duration(minutes: 2)),
      );
      final restarted = await open();
      try {
        expect((await restarted.repository.restore())?.id, 'A');
        await whenReady(
          restarted.repository,
          (status) => status.lastSync != null,
        );
        expect(sessions.saved!.accessToken, 'renewed-A');
        expect(sessions.saved!.refreshToken, 'rotated-A');
        await restarted.repository.endSession();
        expect(sessions.saved, isNull);
        expect(restarted.repository.account.value, isNull);
      } finally {
        await restarted.repository.close();
        await restarted.network.close();
      }
    },
  );

  test(
    'drafts, feedback and photos survive restarts; lost acknowledgments are idempotent',
    () async {
      server.rows['resolved'] = _remoteReport(
        _draft('resolved'),
        status: ReportStatus.resolved,
      );
      final first = await open();
      final repo = first.repository;
      try {
        await repo.signIn(email: 'a@example.invalid', password: 'password');
        await whenReady(repo, (status) => status.lastSync != null);
        expect(
          (await repo.campusMaps()).single.map?.venues.single.name,
          'Block A · Ground · A101',
        );
        first.network.add(false);
        await whenReady(repo, (status) => !status.online);
        await repo.saveDraft({
          'id': 'offline',
          'details': 'Unsaved-to-cloud draft',
        });
        expect((await repo.draft())?['id'], 'offline');
      } finally {
        await repo.close();
        await first.network.close();
      }

      final second = await open(online: false);
      final offline = second.repository;
      try {
        expect((await offline.restore())?.id, 'A');
        expect((await offline.draft())?['details'], 'Unsaved-to-cloud draft');
        await offline.submit(_draft('offline', photos: [_photo]));
        await offline.giveFeedback('resolved', (
          rating: 4,
          comment: 'Thank you.',
        ));
        expect(await offline.draft(), isNull);
        expect(
          (await offline.reports()).map((value) => value.draft.id),
          containsAll(['offline', 'resolved']),
        );
        expect((await offline.assignedLocations()).single.id, 'venue-A');
        expect((await offline.campusMaps()).single.name, 'Main Campus');
        expect(
          (await offline.reports())
              .singleWhere((row) => row.draft.id == 'resolved')
              .feedback
              ?.rating,
          4,
        );
        expect(server.rows.containsKey('offline'), isFalse);
        server.loseNextReportResponse = true;
        second.network.add(true);
        await whenReady(offline, (status) => status.error != null);
        expect(server.rows.containsKey('offline'), isTrue);
        expect(offline.syncStatus.value.pending, hasLength(2));
      } finally {
        await offline.close();
        await second.network.close();
      }

      final third = await open();
      try {
        await third.repository.restore();
        await whenReady(
          third.repository,
          (status) =>
              status.lastSync != null &&
              status.pending.isEmpty &&
              !status.syncing,
        );
        expect(server.reportPostCount, 2);
        expect(server.rows.length, 2);
        expect(
          server.rows['resolved']!['report_feedback'],
          containsPair('rating', 4),
        );
        final reports = await third.repository.reports();
        final synced = reports.singleWhere((r) => r.draft.id == 'offline');
        expect(await third.repository.photosFor(synced), [_photo]);
        expect(
          reports.singleWhere((r) => r.draft.id == 'resolved').feedbackAt,
          isNotNull,
        );
      } finally {
        await third.repository.close();
        await third.network.close();
      }
      final bytes = await File(
        '${directory.path}/campuscare-test.sqlite',
      ).readAsBytes();
      expect(ascii.decode(bytes.take(16).toList()), 'SQLite format 3\u0000');
      final persisted = latin1.decode(bytes);
      expect(persisted, isNot(contains('Broken lamp')));
      expect(persisted, isNot(contains('Thank you.')));
      expect(persisted, isNot(contains(_photo)));
    },
  );

  test(
    'account switching isolates queued work and revoked assignments can be discarded',
    () async {
      final client = await open();
      final repo = client.repository;
      try {
        await repo.signIn(email: 'a@example.invalid', password: 'password');
        await whenReady(repo, (status) => status.lastSync != null);
        client.network.add(false);
        await whenReady(repo, (status) => !status.online);
        await repo.submit(_draft('private-A'));
        await repo.saveDraft({'id': 'draft-A', 'details': 'Owner only'});
        await repo.endSession();
        await repo.signIn(email: 'b@example.invalid', password: 'password');
        await whenReady(repo, (status) => status.pending.isEmpty);
        expect(await repo.reports(), isEmpty);
        expect(await repo.draft(), isNull);
        expect(await repo.campusMaps(), isEmpty);
        await repo.endSession();

        await repo.signIn(email: 'a@example.invalid', password: 'password');
        expect((await repo.reports()).single.draft.id, 'private-A');
        expect((await repo.draft())?['id'], 'draft-A');
        server.revokeCampus = true;
        client.network.add(true);
        await whenReady(
          repo,
          (status) =>
              status.lastSync != null &&
              !status.syncing &&
              status.pending.any((item) => item.error != null),
        );
        expect(await repo.assignedLocations(), isEmpty);
        expect(await repo.campusMaps(), isEmpty);
        expect(server.rows, isEmpty);
        await repo.discardFailed('report:private-A');
        expect(await repo.reports(), isEmpty);
        expect(repo.syncStatus.value.pending, isEmpty);
      } finally {
        await repo.close();
        await client.network.close();
      }
    },
  );
}

class _SyncScreenRepository implements OfflineReporterRepository {
  _SyncScreenRepository() {
    setStatus(online: false);
  }

  @override
  final account = ValueNotifier<Reporter?>(const (
    id: 'A',
    email: 'a@example.invalid',
    role: ReporterRole.student,
    name: null,
  ));
  @override
  final syncStatus = ValueNotifier<ReporterSyncStatus>((
    online: false,
    syncing: false,
    error: null,
    lastSync: null,
    pending: const [],
  ));

  int manualRequests = 0;
  Completer<void>? _running;

  void setStatus({
    required bool online,
    bool syncing = false,
    DateTime? lastSync,
    String? error,
    List<PendingOperation> queued = const [],
  }) {
    syncStatus.value = (
      online: online,
      syncing: syncing,
      error: error,
      lastSync: lastSync,
      pending: queued,
    );
  }

  @override
  Future<void> synchronize() async {
    manualRequests++;
    if (!syncStatus.value.online) {
      setStatus(
        online: false,
        error: 'You are offline. Your changes are saved on this device.',
      );
      return;
    }
    _running = Completer<void>();
    setStatus(online: true, syncing: true);
    return _running!.future;
  }

  void completeSync() {
    setStatus(online: true, lastSync: DateTime.utc(2026, 12, 11));
    _running!.complete();
  }

  @override
  bool get directTables => false;
  @override
  Future<List<CampusReport>> reports() async => const [];
  @override
  Future<List<ReporterCampusMap>> campusMaps() async => const [];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _TestSessions implements ReporterSessionStore {
  SupabaseReporterSession? saved;
  @override
  Future<void> clear() async => saved = null;
  @override
  Future<SupabaseReporterSession?> read() async => saved;
  @override
  Future<void> write(SupabaseReporterSession session) async => saved = session;
}

Map<String, dynamic> _remoteReport(
  ReportDraft draft, {
  ReportStatus status = ReportStatus.pending,
}) {
  final date = DateTime.utc(2026, 12, 8).toIso8601String();
  return {
    ...draft.toJson()..remove('photos'),
    'status': status.name,
    'created_at': date,
    'report_updates': [
      {'status': status.name, 'created_at': date, 'note': null},
    ],
    'report_feedback': null,
  };
}

class _TestSupabase {
  final rows = <String, Map<String, dynamic>>{};
  String? registrationEmail;
  bool loseNextReportResponse = false;
  bool revokeCampus = false;
  int reportPostCount = 0;
  Map? normalizedRequest;
  final _attachments = <String, List<dynamic>>{};

  static const _locations = [
    {
      'id': 'venue-A',
      'campus_id': 'campus-A',
      'campus': 'Main Campus',
      'block': 'Block A',
      'floor': 'Ground',
      'room': 'A101',
      'latitude': 3.217,
      'longitude': 101.731,
    },
  ];
  static const _maps = [
    {
      'id': 'campus-A',
      'name': 'Main Campus',
      'map_geojson': {
        'type': 'FeatureCollection',
        'features': [
          {
            'properties': {'kind': 'boundary'},
            'geometry': {
              'type': 'Polygon',
              'coordinates': [
                [
                  [101.73, 3.216],
                  [101.732, 3.216],
                  [101.732, 3.218],
                  [101.73, 3.218],
                  [101.73, 3.216],
                ],
              ],
            },
          },
        ],
      },
    },
  ];

  http.Response _json(Object? body, [int status = 200]) => http.Response(
    jsonEncode(body),
    status,
    headers: {'content-type': 'application/json'},
  );

  Future<http.Response> request(http.Request request) async {
    final path = request.url.path;
    final body = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    final token = request.headers['authorization'];
    final id = token?.split('-').last;
    switch (path) {
      case '/auth/v1/signup':
        registrationEmail = body['email'] as String;
        return _json({});
      case '/auth/v1/token':
        final refreshed =
            request.url.queryParameters['grant_type'] == 'refresh_token';
        final user = refreshed
            ? (body['refresh_token'] as String).split('-').last
            : (body['email'] == 'a@example.invalid' ? 'A' : 'B');
        return _json({
          'access_token': refreshed ? 'renewed-$user' : 'access-$user',
          'refresh_token': refreshed ? 'rotated-$user' : 'refresh-$user',
          'expires_in': 3600,
          'user': {
            'id': user,
            'email': '${user.toLowerCase()}@example.invalid',
          },
        });
      case '/auth/v1/logout':
        return http.Response('', 204);
      case '/rest/v1/rpc/cc_reporter_profile':
      case '/rest/v1/reporter_profiles':
        return _json([
          {'role': 'student'},
        ]);
      case '/rest/v1/rpc/cc_reporter_categories':
        return _json([
          {'id': 'electrical-id', 'name': 'Electrical'},
        ]);
      case '/rest/v1/rpc/cc_reporter_locations':
      case '/rest/v1/rpc/my_reporter_locations':
        return _json(id == 'A' && !revokeCampus ? _locations : []);
      case '/rest/v1/rpc/cc_reporter_campuses':
      case '/rest/v1/rpc/my_reporter_campuses':
        return _json(id == 'A' && !revokeCampus ? _maps : []);
      case '/rest/v1/rpc/cc_reporter_reports':
      case '/rest/v1/campus_reports':
        if (id != 'A') return _json([]);
        final filter =
            request.url.queryParameters['id'] ??
            request.url.queryParameters['target'];
        return _json(
          rows.values
              .where(
                (row) =>
                    filter == null ||
                    filter == 'eq.${row['id']}' ||
                    filter == row['id'],
              )
              .toList(),
        );
      case '/rest/v1/rpc/cc_submit_report':
      case '/rest/v1/rpc/submit_campus_report':
      case '/rest/v1/rpc/submit_campus_report_with_photos':
        expect(id, 'A');
        if (revokeCampus) return _json({'code': 'CC001'}, 400);
        reportPostCount++;
        final payload = body['report'] as Map;
        if (path.endsWith('/cc_submit_report')) normalizedRequest = payload;
        final reportId = payload['id'] as String;
        final photos = payload['photos'] as List? ?? [];
        rows.putIfAbsent(reportId, () => _remoteReport(_draft(reportId)));
        _attachments.putIfAbsent(reportId, () => photos);
        if (loseNextReportResponse) {
          loseNextReportResponse = false;
          return _json({}, 503);
        }
        return http.Response('', 204);
      case '/rest/v1/report_feedback':
        expect(id, 'A');
        expect(body['reporter_id'], 'A');
        final row = rows[body['report_id']]!;
        row['report_feedback'] ??= {
          'rating': body['rating'],
          'comment': body['comment'],
          'created_at': DateTime.utc(2026, 12, 8).toIso8601String(),
        };
        return http.Response('', 204);
      case '/rest/v1/report_photos':
        final reportId = (request.url.queryParameters['report_id'] ?? '')
            .substring(3);
        return _json(
          id == 'A'
              ? [
                  for (final photo in _attachments[reportId] ?? [])
                    {'data': photo},
                ]
              : [],
        );
      default:
        throw StateError('Unexpected path $path');
    }
  }
}
