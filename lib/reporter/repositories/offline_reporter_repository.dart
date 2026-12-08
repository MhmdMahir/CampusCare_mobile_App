import 'dart:async';

import 'package:flutter/foundation.dart';

import '../database/reporter_local_store.dart';
import '../database/reporter_session_store.dart';
import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/pending_operation.dart';
import '../models/reporter_campus_map.dart';
import '../models/tarumt_campus.dart';
import '../services/reporter_repository.dart';

typedef ReporterSyncStatus = ({
  bool online,
  bool syncing,
  String? error,
  DateTime? lastSync,
  List<PendingOperation> pending,
});

class OfflineReporterRepository
    implements ReporterRepository, ReporterAccountActions {
  OfflineReporterRepository(
    this._cloud,
    this._local,
    this._sessions,
    Stream<bool> connectivity,
  ) {
    _connection = connectivity.distinct().listen(
      (available) {
        _online = available;
        _publish();
        if (available) unawaited(synchronize());
      },
      onError: (Object _) {
        // Keep periodic HTTP synchronization when the platform monitor is unavailable.
      },
    );
  }

  final SharedReporterRepository _cloud;
  final ReporterLocalStore _local;
  final ReporterSessionStore _sessions;
  late final StreamSubscription<bool> _connection;
  final account = ValueNotifier<Reporter?>(null);
  final syncStatus = ValueNotifier<ReporterSyncStatus>((
    online: true,
    syncing: false,
    error: null,
    lastSync: null,
    pending: const [],
  ));

  Future<void>? _running;
  Future<void> _sessionWrites = Future.value();
  Timer? _poll;
  int _generation = 0;
  bool _rerun = false;
  bool _online = true;
  bool _disposed = false;
  String? _error;
  DateTime? _lastSync;
  List<PendingOperation> _pending = const [];

  @override
  bool get isDemo => false;
  bool get directTables => _cloud.directTables;

  ({int generation, ReporterLocalAccount local}) get _active {
    final reporter = account.value;
    if (reporter == null) throw const ReporterSessionExpired();
    return (generation: _generation, local: _local.forAccount(reporter.id));
  }

  bool _current(int generation) => !_disposed && generation == _generation;

  Future<void> _writeSession(Future<void> Function() action) {
    final write = _sessionWrites.then((_) => action());
    _sessionWrites = write.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return write;
  }

  Future<Reporter?> restore() async {
    final generation = _generation;
    final saved = await _sessions.read();
    if (saved == null || !_current(generation)) return null;
    _cloud.session = saved;
    _activate(saved.reporter);
    return saved.reporter;
  }

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  }) async {
    final generation = ++_generation;
    final session = await _cloud.auth.signIn(email, password);
    if (!_current(generation)) throw const ReporterSessionExpired();
    await _writeSession(() async {
      if (_current(generation)) await _sessions.write(session);
    });
    if (!_current(generation)) throw const ReporterSessionExpired();
    _cloud.session = session;
    _activate(session.reporter);
    return session.reporter;
  }

  void _activate(Reporter reporter) {
    _generation++;
    _error = null;
    _pending = const [];
    _lastSync = null;
    _poll?.cancel();
    account.value = reporter;
    _poll = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(synchronize()),
    );
    unawaited(_reloadQueueAndSync(_active));
  }

  @override
  void signOut() => unawaited(
    endSession().catchError((Object error) {
      _error = 'Could not clear the saved session. Try signing out again.';
      _publish();
    }),
  );

  Future<void> endSession() async {
    final session = _cloud.session;
    _generation++;
    _poll?.cancel();
    _cloud.signOut();
    _pending = const [];
    _lastSync = null;
    _error = null;
    account.value = null;
    _publish();
    await _writeSession(_sessions.clear);
    if (session != null && _online) {
      unawaited(_cloud.auth.signOut(session).catchError((Object _) {}));
    }
  }

  @override
  Future<void> register(String email, String password) =>
      _cloud.register(email, password);

  @override
  Future<void> requestPasswordReset(String email) =>
      _cloud.requestPasswordReset(email);

  @override
  Future<void> resetPassword(String email, String code, String password) =>
      _cloud.resetPassword(email, code, password);

  @override
  Future<List<CampusReport>> reports() => _active.local.reports();

  @override
  Future<List<AssignedLocation>> assignedLocations() async {
    final active = _active;
    final saved = await active.local.locations();
    if (saved != null) return saved;
    await synchronize();
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    final locations = await active.local.locations();
    if (locations != null) return locations;
    throw const ReporterException(
      'Assigned locations are not cached yet. Connect and sync to load them.',
    );
  }

  late final _referenceMap = TarumtCampus.load();

  Future<List<ReporterCampusMap>> campusMaps() async {
    final active = _active;
    final locations = await active.local.locations() ?? const [];
    if (directTables) {
      final map = await _referenceMap;
      if (!_current(active.generation)) return const [];
      return [
        ReporterCampusMap(
          'tarumt-reference',
          'TAR UMT Kuala Lumpur · Reference map',
          map.withVenues([
            for (final venue in locations)
              if (venue.point case final point?)
                (id: venue.id, name: venue.label, point: point),
          ]),
          locations,
          attribution: '© OpenStreetMap contributors',
        ),
      ];
    }
    final rows = await active.local.mapRows() ?? const [];
    if (!_current(active.generation)) return const [];
    final byId = {
      for (final location in locations)
        location.campusId: <String, dynamic>{
          'id': location.campusId,
          'name': location.campus,
        },
      for (final row in rows) row['id'] as String: row,
    };
    final assignedCampuses = locations
        .map((location) => location.campusId)
        .toSet();
    return [
      for (final entry in byId.entries)
        if (assignedCampuses.contains(entry.key))
          ReporterCampusMap.fromJson(entry.value, locations),
    ];
  }

  Future<Map<String, String>> categories() async {
    if (!_cloud.normalized) return _cloud.categories();
    final active = _active;
    final cached = await active.local.categories();
    if (cached != null) return cached;
    await synchronize();
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    return await active.local.categories() ??
        (throw const ReporterException(
          'Report categories are not cached yet. Connect and sync to load them.',
        ));
  }

  Future<Map<String, dynamic>?> draft() async {
    final active = _active;
    final value = await active.local.draft();
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    return value;
  }

  Future<void> saveDraft(Map<String, dynamic> draft) =>
      _active.local.saveDraft(draft);

  @override
  Future<void> submit(ReportDraft draft) async {
    if (directTables && draft.photos.isNotEmpty) {
      throw const ReporterException(
        'Photo uploads are unavailable for this database.',
      );
    }
    if (draft.locationId == null ||
        draft.category.trim().isEmpty ||
        draft.title.trim().isEmpty ||
        draft.title.trim().runes.length > 100 ||
        draft.details.trim().isEmpty ||
        draft.details.trim().runes.length > 2000) {
      throw const ReporterException(
        'Choose an assigned location and enter a valid report title and description.',
      );
    }
    final active = _active;
    final catalog = await categories();
    if (!catalog.containsKey(draft.categoryId ?? draft.category)) {
      throw const ReporterException('Choose an available report category.');
    }
    final valid = (await active.local.locations())?.any(
      (location) => location.id == draft.locationId,
    );
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    if (valid != true) throw const LocationAssignmentException();
    await active.local.enqueue(PendingOperation.report(draft));
    unawaited(_reloadQueueAndSync(active));
  }

  @override
  Future<void> giveFeedback(
    String reportId,
    ResolutionFeedback feedback,
  ) async {
    if (directTables) {
      throw const ReporterException(
        'Feedback is unavailable for this database.',
      );
    }
    if (feedback.rating < 1 ||
        feedback.rating > 5 ||
        feedback.comment.runes.length > 1000) {
      throw const ReporterException(
        'Choose a rating from one to five and keep your comment under 1000 characters.',
      );
    }
    final active = _active;
    final report = (await active.local.reports())
        .where((item) => item.draft.id == reportId)
        .firstOrNull;
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    if (report?.status != ReportStatus.resolved || report?.feedback != null) {
      throw const ReporterException(
        'Feedback is available once per resolved report.',
      );
    }
    await active.local.enqueue(PendingOperation.feedback(reportId, feedback));
    unawaited(_reloadQueueAndSync(active));
  }

  @override
  Future<List<String>> photosFor(CampusReport report) async {
    final active = _active;
    if (report.draft.photos.isNotEmpty) return report.draft.photos;
    final cached = await active.local.photos(report.draft.id);
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    if (cached != null) return cached;
    if (!_online) {
      throw const ReporterException('These photos are not cached yet.');
    }
    try {
      final photos = await _cloud.photosFor(report);
      if (!_current(active.generation)) throw const ReporterSessionExpired();
      await active.local.cachePhotos(report.draft.id, photos);
      return photos;
    } on ReporterApiException catch (error) {
      if (error.status == 401) unawaited(synchronize());
      rethrow;
    }
  }

  Future<void> retryFailed(String key) async {
    final active = _active;
    if (!_pending.any((item) => item.key == key && item.error != null)) return;
    await active.local.retry(key);
    await _reloadQueueAndSync(active);
  }

  Future<void> discardFailed(String key) async {
    final active = _active;
    if (!_pending.any((item) => item.key == key && item.error != null)) return;
    await active.local.discard(key);
    await _reloadQueue(active);
  }

  Future<void> _reloadQueueAndSync(
    ({int generation, ReporterLocalAccount local}) active,
  ) async {
    try {
      await _reloadQueue(active);
      if (!_current(active.generation)) return;
      if (_running != null) _rerun = true;
      await synchronize();
    } catch (_) {
      if (!_current(active.generation)) return;
      _error = 'Could not read the local synchronization queue.';
      _publish();
    }
  }

  Future<void> _reloadQueue(
    ({int generation, ReporterLocalAccount local}) active,
  ) async {
    final items = await active.local.pending();
    if (_current(active.generation)) {
      _pending = items;
      _publish();
    }
  }

  Future<void> synchronize() {
    if (_disposed || account.value == null || !_online) return Future.value();
    return _running ??= _run(_active).whenComplete(() {
      _running = null;
      _publish();
      if (_rerun) {
        _rerun = false;
        unawaited(synchronize());
      }
    });
  }

  Future<void> _renew(int generation, {bool force = false}) async {
    final session = _cloud.session!;
    if (!force &&
        session.expiresAt.isAfter(
          DateTime.now().add(const Duration(minutes: 1)),
        )) {
      return;
    }
    final refreshed = await _cloud.auth.refresh(session);
    if (!_current(generation)) return;
    await _writeSession(() => _sessions.write(refreshed));
    if (_current(generation)) _cloud.session = refreshed;
  }

  Future<void> _run(
    ({int generation, ReporterLocalAccount local}) active,
  ) async {
    // Defer the first notification until synchronize() has stored the in-flight future.
    await Future<void>.value();
    if (!_current(active.generation)) return;
    _publish();
    try {
      await _renew(active.generation);
      if (!_current(active.generation)) return;
      try {
        await _synchronizeAccount(active);
      } on ReporterApiException catch (error) {
        if (error.status != 401 || !_current(active.generation)) rethrow;
        await _renew(active.generation, force: true);
        if (_current(active.generation)) await _synchronizeAccount(active);
      }
      if (_current(active.generation)) {
        _lastSync = DateTime.now();
        _error = null;
      }
    } on ReporterNetworkException catch (error) {
      if (_current(active.generation)) _error = error.message;
    } on ReporterSessionExpired catch (error) {
      if (_current(active.generation)) await _expire(error);
    } on ReporterAccessRevoked catch (error) {
      if (_current(active.generation)) await _expire(error);
    } catch (error) {
      if (_current(active.generation)) {
        _error = error is ReporterException
            ? error.message
            : 'Could not synchronize. Your unsent changes are still saved.';
      }
    } finally {
      try {
        if (_current(active.generation)) await _reloadQueue(active);
      } catch (_) {
        if (_current(active.generation)) {
          _error = 'Could not read the local synchronization queue.';
        }
      }
    }
  }

  Future<void> _expire(ReporterException error) async {
    try {
      await endSession();
      if (account.value != null) return;
      _error = error.message;
    } catch (_) {
      if (account.value != null) return;
      _error =
          'The session ended, but saved sign-in details could not be cleared.';
    }
  }

  Future<void> _synchronizeAccount(
    ({int generation, ReporterLocalAccount local}) active,
  ) async {
    final local = active.local;
    await _cloud.auth.checkProfile(_cloud.session!);
    if (!_current(active.generation)) return;
    final categories = await _cloud.categories();
    if (!_current(active.generation)) return;
    await local.storeCategories(categories);
    for (final operation in await local.pending()) {
      if (!_current(active.generation) || !_online) return;
      if (operation.error != null) continue;
      try {
        switch (operation.kind) {
          case SyncOperationKind.report:
            await _cloud.submit(operation.draft);
          case SyncOperationKind.feedback:
            await _cloud.giveFeedback(operation.reportId, operation.feedback);
        }
      } on LocationAssignmentException catch (error) {
        if (_current(active.generation)) {
          await local.fail(operation, error.message);
        }
        continue;
      } on ReporterApiException catch (error) {
        if (error.status == 401 || error.retryable) rethrow;
        if (_current(active.generation)) {
          await local.fail(operation, error.message);
        }
        continue;
      }
      if (!_current(active.generation)) return;
      final canonical = await _cloud.report(operation.reportId);
      if (!_current(active.generation)) return;
      await local.confirm(operation, canonical);
    }
    if (!_current(active.generation) || !_online) return;
    final reports = await _cloud.reports();
    if (!_current(active.generation)) return;
    await local.replaceReports(reports);
    if (!_current(active.generation)) return;
    final locations = await _cloud.assignedLocations();
    if (!_current(active.generation)) return;
    await local.storeLocations(locations);
    if (!_current(active.generation)) return;
    final maps = await _cloud.campusMaps();
    if (_current(active.generation)) await local.storeMaps(maps);
  }

  void _publish() {
    if (_disposed) return;
    syncStatus.value = (
      online: _online,
      syncing: _running != null,
      error: _error,
      lastSync: _lastSync,
      pending: List.unmodifiable(_pending),
    );
  }

  Future<void> close() async {
    _disposed = true;
    _generation++;
    _poll?.cancel();
    await _connection.cancel();
    await _running;
    await _sessionWrites;
    account.dispose();
    syncStatus.dispose();
    await _local.close();
  }
}
