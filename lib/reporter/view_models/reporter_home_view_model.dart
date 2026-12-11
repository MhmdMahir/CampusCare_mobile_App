import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../models/campus_reports.dart';
import '../models/reporter_campus_map.dart';
import '../repositories/offline_reporter_repository.dart';
import '../services/reporter_repository.dart';

class ReporterHomeViewModel extends ChangeNotifier {
  ReporterHomeViewModel(this._repository) {
    if (_repository case final OfflineReporterRepository offline) {
      _offline = offline;
      offline.syncStatus.addListener(_syncChanged);
    } else {
      _poll = Timer.periodic(const Duration(seconds: 30), (_) {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          refresh();
        }
      });
    }
    unawaited(_load());
  }

  final ReporterRepository _repository;
  Timer? _poll;
  OfflineReporterRepository? _offline;
  ReporterSyncStatus? get sync => _offline?.syncStatus.value;
  List<ReporterCampusMap> maps = const [];

  ReporterSyncStatus? _lastStatus;

  void _syncChanged() {
    if (_offline!.account.value == null) return;
    final previous = _lastStatus;
    final current = sync!;
    _lastStatus = current;
    notifyListeners();
    if (previous == null ||
        (previous.syncing && !current.syncing) ||
        !listEquals(
          previous.pending.map((item) => (item.key, item.error)).toList(),
          current.pending.map((item) => (item.key, item.error)).toList(),
        )) {
      unawaited(_load());
    }
  }

  Future<void> retryChange(String key) async {
    await _offline?.retryFailed(key);
  }

  Future<void> discardChange(String key) async {
    await _offline?.discardFailed(key);
  }

  int _request = 0;
  bool _disposed = false;
  List<CampusReport> reports = const [];
  ReportStatus? filter;
  String query = '';
  String? error;
  int tab = 0;
  bool initialLoading = true;

  Future<void> refresh() async {
    await _offline?.synchronize();
    if (!_disposed && (_offline == null || _offline!.account.value != null)) {
      await _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    try {
      final updated = await _repository.reports();
      final campusMaps = await _offline?.campusMaps();
      if (_disposed || request != _request) return;
      reports = List.unmodifiable(updated);
      if (campusMaps != null) maps = List.unmodifiable(campusMaps);
      error = null;
    } catch (failure) {
      if (_disposed || request != _request) return;
      error = failure is ReporterException
          ? failure.message
          : 'Could not refresh reports. Try again.';
    }
    initialLoading = false;
    notifyListeners();
  }

  void selectTab(int index) {
    tab = index;
    notifyListeners();
  }

  void selectFilter(ReportStatus? status) {
    filter = status;
    notifyListeners();
  }

  void search(String value) {
    query = value.trim().toLowerCase();
    notifyListeners();
  }

  void reportSubmitted(ReportDraft draft, {required bool openReports}) {
    if (!reports.any((report) => report.draft.id == draft.id)) {
      reports = List.unmodifiable([
        CampusReport(draft, [
          (status: ReportStatus.pending, date: DateTime.now(), note: null),
        ]),
        ...reports,
      ]);
    }
    if (openReports) {
      filter = null;
      query = '';
    }
    selectTab(openReports ? 1 : 0);
    unawaited(_load());
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _offline?.syncStatus.removeListener(_syncChanged);
    super.dispose();
  }
}
