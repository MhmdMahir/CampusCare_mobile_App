import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:sqflite_common/sqlite_api.dart';

import '../../shared/data_management/offline_first.dart';
import '../database/reporter_local_store.dart';
import '../database/reporter_session_store.dart';
import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/pending_operation.dart';
import '../models/reporter_campus_map.dart';
import '../models/tarumt_campus.dart';
import '../services/reporter_repository.dart';
import '../services/supabase_reporter_auth.dart';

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
    Stream<bool>? connectivity, {
    OfflineFirst? offline,
  }) : _offline =
           offline ??
           OfflineFirst.attach(
             _local.shared,
             _cloud.remote,
             connectivity: connectivity,
           ) {
    _offline.sync.status.addListener(_publish);
    _ready = _register();
  }

  final SharedReporterRepository _cloud;
  final ReporterLocalStore _local;
  final ReporterSessionStore _sessions;
  final OfflineFirst _offline;
  late final Future<void> _ready;
  Future<void> get ready => _ready;

  Future<void> _register() async {
    await _offline.registerCustom(
      ReporterLocalStore.reportSchema,
      SyncJob(
        ReporterLocalStore.reportSchema.name,
        before: _syncCategories,
        push: _push,
        pull: _pull,
        onFailure: (txn, op, failure) =>
            _local.forAccount(op.account).fail(txn, op, failure),
      ),
    );
    await _offline.local.register(ReporterLocalStore.photoSchema);
  }

  final account = ValueNotifier<Reporter?>(null);
  final syncStatus = ValueNotifier<ReporterSyncStatus>((
    online: true,
    syncing: false,
    error: null,
    lastSync: null,
    pending: const [],
  ));

  Future<void> _sessionWrites = Future.value();
  int _generation = 0;
  bool _disposed = false;
  String? _sessionError;

  bool get _online => _offline.sync.online;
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
    await _ready;
    final saved = await _sessions.read();
    if (saved == null || !_current(generation)) return null;
    return _activate(saved, generation);
  }

  @override
  Future<Reporter> signIn({String email = '', String password = ''}) async {
    final generation = ++_generation;
    final session = await _cloud.auth.signIn(email, password);
    if (!_current(generation)) throw const ReporterSessionExpired();
    return _activate(session, generation, persist: true);
  }

  Future<Reporter> _activate(
    SupabaseReporterSession session,
    int generation, {
    bool persist = false,
  }) async {
    await _ready;
    await _local.forAccount(session.reporter.id).migrate();
    if (!_current(generation)) throw const ReporterSessionExpired();
    if (persist) {
      await _writeSession(() async {
        if (_current(generation)) await _sessions.write(session);
      });
    }
    if (!_current(generation)) throw const ReporterSessionExpired();
    final activeGeneration = ++_generation;
    _sessionError = null;
    _cloud.session = session;
    account.value = session.reporter;
    _offline.sync.setSession(
      OfflineSession(
        session.reporter.id,
        accessToken: () =>
            _cloud.session?.accessToken ??
            (throw const ReporterSessionExpired()),
        prepare: (force) => _renew(activeGeneration, force: force),
        expired: _expire,
        classify: _classify,
      ),
    );
    return session.reporter;
  }

  @override
  void signOut() => unawaited(
    endSession().catchError((Object error) {
      _sessionError =
          'Could not clear the saved session. Try signing out again.';
      _publish();
    }),
  );

  Future<void> endSession() async {
    final session = _cloud.session;
    _generation++;
    _cloud.signOut();
    _sessionError = null;
    account.value = null;
    _offline.sync.setSession(null);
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
  Future<List<CampusReport>> reports() async {
    final active = _active;
    final reports = await active.local.reports();
    if (!_current(active.generation)) throw const ReporterSessionExpired();
    return reports;
  }

  @override
  Future<List<AssignedLocation>> assignedLocations() async {
    final active = _active;
    final saved = await active.local.locations();
    if (!_current(active.generation)) throw const ReporterSessionExpired();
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
    if (!_current(active.generation)) throw const ReporterSessionExpired();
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
    if (draft.photos.length > (directTables ? 1 : 3)) {
      throw ReporterException(
        directTables
            ? 'Attach at most one report photo.'
            : 'Attach at most three report photos.',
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
    if (_current(active.generation)) _offline.sync.changed();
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
    if (_current(active.generation)) _offline.sync.changed();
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
    await active.local.retry(key);
    if (_current(active.generation)) _offline.sync.changed();
  }

  Future<void> discardFailed(String key) async {
    final active = _active;
    await active.local.discard(key);
    if (_current(active.generation)) {
      await _offline.sync.refreshStatus(_offline.sync.generation);
    }
  }

  Future<void> synchronize() => _offline.syncNow();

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

  SyncFailure? _classify(Object error) => switch (error) {
    ReporterSessionExpired(:final message) ||
    ReporterAccessRevoked(
      :final message,
    ) => SyncFailure(SyncFailureKind.expired, message),
    ReporterNetworkException(:final message) => SyncFailure(
      SyncFailureKind.temporary,
      message,
    ),
    ReporterApiException(:final message, :final status, :final retryable) =>
      SyncFailure(
        status == 401
            ? SyncFailureKind.expired
            : (retryable
                  ? SyncFailureKind.temporary
                  : SyncFailureKind.rejected),
        message,
      ),
    ReporterException(:final message) => SyncFailure(
      SyncFailureKind.rejected,
      message,
    ),
    _ => null,
  };

  Future<void> _expire(String message) async {
    try {
      await endSession();
      if (account.value != null) return;
      _sessionError = message;
    } catch (_) {
      if (account.value != null) return;
      _sessionError =
          'The session ended, but saved sign-in details could not be cleared.';
    }
    _publish();
  }

  Future<void> _syncCategories(SyncContext context) async {
    final session = _cloud.session ?? (throw const ReporterSessionExpired());
    await _cloud.auth.checkProfile(session);
    if (!context.isCurrent() || !context.isOnline()) return;
    final categories = await _cloud.categories();
    if (context.isCurrent()) {
      await _local.forAccount(context.account).storeCategories(categories);
    }
  }

  Future<Future<void> Function(Transaction)> _push(
    SyncContext context,
    QueuedWrite change,
  ) async {
    final operation = ReporterLocalAccount.fromQueue(change);
    switch (operation.kind) {
      case SyncOperationKind.report:
        await _cloud.submit(operation.draft);
      case SyncOperationKind.feedback:
        await _cloud.giveFeedback(operation.reportId, operation.feedback);
    }
    if (!context.isCurrent()) throw const ReporterSessionExpired();
    final canonical = await _cloud.findReport(operation.reportId);
    if (canonical == null) {
      throw const SyncFailure(
        SyncFailureKind.temporary,
        'The server has not returned the report yet.',
      );
    }
    if (operation.kind == SyncOperationKind.report &&
        (canonical.draft.title.trim() != operation.draft.title.trim() ||
            canonical.draft.details.trim() != operation.draft.details.trim())) {
      throw const SyncFailure(
        SyncFailureKind.conflict,
        'A different report already uses this reference.',
      );
    }
    if (operation.kind == SyncOperationKind.feedback &&
        canonical.feedback != operation.feedback) {
      if (canonical.feedback == null) {
        throw const SyncFailure(
          SyncFailureKind.temporary,
          'The server has not returned the feedback yet.',
        );
      }
      throw const SyncFailure(
        SyncFailureKind.conflict,
        'Feedback was already submitted for this report.',
      );
    }
    return (txn) =>
        _local.forAccount(context.account).confirm(txn, change, canonical);
  }

  Future<void> _pull(SyncContext context) async {
    final local = _local.forAccount(context.account);
    final reports = await _cloud.reports();
    if (!context.isCurrent() || !context.isOnline()) return;
    await local.replaceReports(reports);
    if (!context.isCurrent() || !context.isOnline()) return;
    final locations = await _cloud.assignedLocations();
    if (!context.isCurrent() || !context.isOnline()) return;
    await local.storeLocations(locations);
    if (!context.isCurrent() || !context.isOnline()) return;
    final maps = await _cloud.campusMaps();
    if (!context.isCurrent() || !context.isOnline()) return;
    await local.storeMaps(maps);
    if (!context.isCurrent()) return;
    await _offline.local.transaction(
      (txn) => _offline.local.saveSync(
        txn,
        context.account,
        ReporterLocalStore.reportSchema.name,
        DateTime.now(),
      ),
    );
  }

  void _publish() {
    if (_disposed) return;
    final status = _offline.sync.status.value;
    syncStatus.value = (
      online: status.online,
      syncing: status.syncing,
      error: _sessionError ?? status.error,
      lastSync: status.lastSync,
      pending: List.unmodifiable(
        status.pending
            .where(
              (change) => change.table == ReporterLocalStore.reportSchema.name,
            )
            .map(ReporterLocalAccount.fromQueue),
      ),
    );
  }

  Future<void> close() async {
    _disposed = true;
    _generation++;
    _offline.sync.status.removeListener(_publish);
    try {
      await _ready;
      await _sessionWrites;
    } finally {
      await _offline.close();
      account.dispose();
      syncStatus.dispose();
    }
  }
}
