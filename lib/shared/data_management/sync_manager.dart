import 'dart:async';
import 'dart:math';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:sqflite_common/sqlite_api.dart';

import 'local_database.dart';
import 'remote_database.dart';

typedef SyncStatus = ({
  String? account,
  bool online,
  bool syncing,
  List<QueuedWrite> pending,
  DateTime? lastSync,
  String? error,
});

class OfflineSession {
  const OfflineSession(
    this.account, {
    required this.accessToken,
    this.prepare,
    this.expired,
    this.classify,
  });

  final String account;
  final String Function() accessToken;
  final Future<void> Function(bool forceRefresh)? prepare;
  final Future<void> Function(String message)? expired;
  final SyncFailure? Function(Object error)? classify;
}

class SyncContext {
  const SyncContext(this.session, this.isCurrent, this.isOnline);

  final OfflineSession session;
  final bool Function() isCurrent;
  final bool Function() isOnline;

  String get account => session.account;
  String get token {
    if (!isCurrent()) {
      throw const SyncFailure(
        SyncFailureKind.expired,
        'The active account changed.',
      );
    }
    return session.accessToken();
  }
}

class SyncJob {
  const SyncJob(
    this.table, {
    this.before,
    this.push,
    this.pull,
    this.stagePull,
    this.onFailure,
  });

  final String table;
  final Future<void> Function(SyncContext context)? before;
  final Future<Future<void> Function(Transaction)> Function(
    SyncContext context,
    QueuedWrite op,
  )?
  push;
  final Future<void> Function(SyncContext context)? pull;
  // Merge parent rows in registration order, then prune in reverse order.
  final Future<Future<void> Function()?> Function(SyncContext context)?
  stagePull;
  final Future<void> Function(
    Transaction txn,
    QueuedWrite op,
    SyncFailure failure,
  )?
  onFailure;
}

class SyncManager with WidgetsBindingObserver {
  SyncManager(
    this.local, {
    Stream<bool>? connectivity,
    this.interval = const Duration(seconds: 30),
  }) {
    _binding.addObserver(this);
    final lifecycle = _binding.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _network = (connectivity ?? _networkChanges()).distinct().listen(
      (online) {
        _online = online;
        _publish();
        if (online) changed();
      },
      onError: (Object _) {
        // HTTP failures and the foreground timer still provide recovery.
      },
    );
  }

  static Stream<bool> _networkChanges() async* {
    final monitor = Connectivity();
    bool connected(List<ConnectivityResult> list) =>
        list.any((result) => result != ConnectivityResult.none);
    try {
      yield connected(await monitor.checkConnectivity());
      yield* monitor.onConnectivityChanged.map(connected);
    } catch (_) {
      // The platform may not supply a connectivity plugin.
    }
  }

  final WidgetsBinding _binding = WidgetsFlutterBinding.ensureInitialized();
  final LocalDatabase local;
  final Duration interval;
  final _jobs = <String, SyncJob>{};
  late final StreamSubscription<bool> _network;
  final status = ValueNotifier<SyncStatus>((
    account: null,
    online: true,
    syncing: false,
    pending: const [],
    lastSync: null,
    error: null,
  ));

  OfflineSession? _session;
  int _generation = 0;
  Timer? _poll, _retry;
  Future<void>? _flight;
  bool _queuedRun = false, _online = true, _closed = false, _foreground = true;
  List<QueuedWrite> _pending = const [];
  DateTime? _lastSync;
  String? _error;

  bool get online => _online;
  int get generation => _generation;
  bool isCurrent(int generation) => !_closed && generation == _generation;
  String? get account => _session?.account;

  void register(SyncJob job) {
    if (_jobs.containsKey(job.table)) {
      throw StateError('Duplicate sync job for ${job.table}.');
    }
    _jobs[job.table] = job;
  }

  void setSession(OfflineSession? session) {
    _generation++;
    _session = session;
    _pending = const [];
    _lastSync = null;
    _error = null;
    _retry?.cancel();
    _setPoll();
    _publish();
    if (session != null) changed();
  }

  void _setPoll() {
    _poll?.cancel();
    if (_session != null && _foreground) {
      _poll = Timer.periodic(
        interval,
        (_) => unawaited(syncNow(manual: false)),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _setPoll();
    if (_foreground) {
      changed();
    } else {
      _retry?.cancel();
    }
  }

  void changed({bool synchronize = true}) {
    final generation = _generation;
    if (synchronize && _flight != null) _queuedRun = true;
    unawaited(_refreshAndSync(generation, synchronize));
  }

  Future<void> _refreshAndSync(int generation, bool synchronize) async {
    try {
      await refreshStatus(generation);
      if (synchronize && isCurrent(generation) && _foreground) {
        await syncNow(manual: false);
      }
    } catch (_) {
      if (!isCurrent(generation)) return;
      _error = 'Could not read the local synchronization queue.';
      _publish();
    }
  }

  Future<void> refreshStatus(int generation) async {
    final account = this.account;
    if (!isCurrent(generation) || account == null) return;
    final items = await local.getPendingOperations(account);
    if (!isCurrent(generation)) return;
    _pending = items;
    _publish();
    _scheduleRetry(items);
  }

  void _scheduleRetry(List<QueuedWrite> items) {
    _retry?.cancel();
    if (!_online || !_foreground || _closed || _flight != null) return;
    DateTime? next;
    final visited = <(String, String)>{};
    for (final op in items) {
      if (!visited.add((op.table, op.record))) continue;
      final due = op.retryAt;
      if (op.error != null || due == null) continue;
      if (next == null || due.isBefore(next)) next = due;
    }
    if (next == null) return;
    final delay = next.difference(DateTime.now());
    _retry = Timer(
      delay < const Duration(seconds: 1) ? const Duration(seconds: 1) : delay,
      () => unawaited(syncNow(manual: false)),
    );
  }

  Future<void> syncNow({bool manual = true}) {
    final session = _session;
    if (_closed || session == null) return Future.value();
    if (!_online) {
      if (manual) {
        _error = 'You are offline. Your changes are saved on this device.';
        _publish();
      }
      return Future.value();
    }
    final running = _flight;
    if (running != null) return running;
    _retry?.cancel();
    final generation = _generation;
    final context = SyncContext(
      session,
      () => isCurrent(generation),
      () => _online,
    );
    final flight = Future<void>.microtask(() => _run(context, manual))
        .whenComplete(() {
          _flight = null;
          _publish();
          final rerun = _queuedRun;
          _queuedRun = false;
          if (rerun && _foreground) {
            unawaited(syncNow(manual: false));
          } else {
            _scheduleRetry(_pending);
          }
        });
    _flight = flight;
    _publish();
    return flight;
  }

  SyncFailure _failure(SyncContext context, Object error) =>
      context.session.classify?.call(error) ??
      (error is SyncFailure
          ? error
          : const SyncFailure(
              SyncFailureKind.temporary,
              'Could not synchronize. Your unsent changes are still saved.',
            ));

  Future<void> _run(SyncContext context, bool manual) async {
    final generation = _generation;
    if (!context.isCurrent()) return;
    try {
      await context.session.prepare?.call(false);
      String? warning;
      try {
        warning = await _cycle(context, manual);
      } catch (error) {
        if (!context.isCurrent()) return;
        if (_failure(context, error).kind != SyncFailureKind.expired) rethrow;
        final refresh = context.session.prepare;
        if (refresh == null) rethrow;
        await refresh(true);
        if (context.isCurrent()) warning = await _cycle(context, manual);
      }
      if (!context.isCurrent() || !_online) return;
      _error = warning;
      if (warning == null) _lastSync = DateTime.now();
    } catch (error) {
      if (!context.isCurrent()) return;
      final failure = _failure(context, error);
      _error = failure.message;
      if (failure.kind == SyncFailureKind.expired) {
        try {
          await context.session.expired?.call(failure.message);
          if (context.isCurrent()) {
            setSession(null);
            _error = failure.message;
            _publish();
          }
        } catch (_) {
          if (context.isCurrent()) {
            _error = 'Could not clear the saved session.';
          }
        }
      }
    } finally {
      if (context.isCurrent()) {
        try {
          await refreshStatus(generation);
        } catch (_) {
          if (context.isCurrent()) {
            _error = 'Could not read the local synchronization queue.';
          }
        }
      }
    }
  }

  Future<String?> _cycle(SyncContext context, bool manual) async {
    final jobs = _jobs.values.toList();
    final unavailable = <String>{};
    String? warning;
    for (final job in jobs) {
      if (!context.isCurrent() || !_online) return warning;
      try {
        await job.before?.call(context);
      } catch (error) {
        final failure = _failure(context, error);
        if (failure.kind == SyncFailureKind.expired) rethrow;
        unavailable.add(job.table);
        warning ??= failure.message;
      }
    }
    final blocked = <(String, String)>{};
    final confirmed = <(String, String)>{};
    final operations = await local.getPendingOperations(context.account);
    for (var operation in operations) {
      if (!context.isCurrent() || !_online) return warning;
      final job = _jobs[operation.table];
      final key = (operation.table, operation.record);
      if (job?.push == null ||
          unavailable.contains(operation.table) ||
          blocked.contains(key)) {
        continue;
      }
      if (confirmed.contains(key)) {
        final current = await local.getPendingOperations(
          context.account,
          table: operation.table,
          record: operation.record,
        );
        final updated = current
            .where((item) => item.id == operation.id)
            .firstOrNull;
        if (updated == null) continue;
        operation = updated;
      }
      if (!context.isCurrent() || !_online) return warning;
      if (operation.error != null ||
          (!manual &&
              operation.retryAt != null &&
              operation.retryAt!.isAfter(DateTime.now()))) {
        blocked.add(key);
        continue;
      }
      try {
        final confirm = await job!.push!(context, operation);
        if (!context.isCurrent()) return warning;
        await local.transaction((txn) async {
          if (!context.isCurrent()) return;
          await confirm(txn);
          await local.markOperationSynced(txn, operation);
        });
        confirmed.add(key);
      } catch (error) {
        if (!context.isCurrent()) return warning;
        final failure = _failure(context, error);
        if (failure.kind == SyncFailureKind.expired) rethrow;
        blocked.add(key);
        final temporary = failure.kind == SyncFailureKind.temporary;
        final retryAt = temporary && operation.attempts < 6
            ? DateTime.now().add(
                Duration(seconds: min(60, 2 << operation.attempts)),
              )
            : null;
        await local.transaction((txn) async {
          if (!context.isCurrent()) return;
          await local.markOperationFailed(
            txn,
            operation,
            failure.message,
            retryAt: retryAt,
            conflict: failure.kind == SyncFailureKind.conflict,
          );
          if (retryAt == null) {
            await job?.onFailure?.call(txn, operation, failure);
          }
        });
        if (temporary) {
          // A lost response may have accepted this write. Retry it before pulling
          // more data for this collection or sending dependent writes.
          unavailable.add(operation.table);
          warning ??= failure.message;
        }
      }
    }
    final prune = <Future<void> Function()>[];
    for (final job in jobs) {
      if (!context.isCurrent() || !_online) return warning;
      if (unavailable.contains(job.table)) continue;
      try {
        await job.pull?.call(context);
        if (await job.stagePull?.call(context) case final finish?) {
          prune.add(finish);
        }
      } catch (error) {
        final failure = _failure(context, error);
        if (failure.kind == SyncFailureKind.expired) rethrow;
        warning ??= failure.message;
      }
    }
    for (final finish in prune.reversed) {
      if (!context.isCurrent() || !_online) return warning;
      try {
        await finish();
      } catch (error) {
        warning ??= _failure(context, error).message;
      }
    }
    return warning;
  }

  void _publish() {
    if (_closed) return;
    status.value = (
      account: account,
      online: _online,
      syncing: _flight != null && account != null,
      pending: List.unmodifiable(_pending),
      lastSync: _lastSync,
      error: _error,
    );
  }

  Future<void> close() async {
    _closed = true;
    _generation++;
    _binding.removeObserver(this);
    _poll?.cancel();
    _retry?.cancel();
    await _network.cancel();
    await _flight;
    status.dispose();
  }
}
