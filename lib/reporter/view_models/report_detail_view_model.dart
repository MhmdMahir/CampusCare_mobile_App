import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/campus_reports.dart';
import '../models/pending_operation.dart';
import '../repositories/offline_reporter_repository.dart';
import '../services/reporter_repository.dart';

class ReportDetailViewModel extends ChangeNotifier {
  ReportDetailViewModel(this._repository, this.report) {
    photos = _repository.photosFor(report);
    if (_repository case final OfflineReporterRepository repo) {
      _offline = repo;
      repo.syncStatus.addListener(_reload);
    }
  }

  final ReporterRepository _repository;
  OfflineReporterRepository? _offline;
  CampusReport report;
  late Future<List<String>> photos;
  String? error;
  bool unavailable = false;
  int _request = 0;
  bool _disposed = false;

  List<PendingOperation> get pending =>
      _offline?.syncStatus.value.pending
          .where((operation) => operation.reportId == report.draft.id)
          .toList() ??
      const [];

  void _reload() {
    if (_offline!.account.value != null &&
        !_offline!.syncStatus.value.syncing) {
      unawaited(_read());
    }
  }

  Future<void> _read({bool loadPhotos = false}) async {
    final request = ++_request;
    try {
      final reports = await _repository.reports();
      if (_disposed || request != _request) return;
      final updated = reports
          .where((item) => item.draft.id == report.draft.id)
          .firstOrNull;
      unavailable = updated == null && _offline != null;
      if (updated != null) report = updated;
      if (loadPhotos && !unavailable) photos = _repository.photosFor(report);
      error = null;
    } catch (failure) {
      if (_disposed || request != _request) return;
      error = failure is ReporterException
          ? failure.message
          : 'Could not refresh this report.';
    }
    notifyListeners();
  }

  Future<void> refresh() async {
    await _offline?.synchronize();
    if (!_disposed && (_offline == null || _offline!.account.value != null)) {
      await _read(loadPhotos: true);
    }
  }

  void retryPhotos() {
    photos = _repository.photosFor(report);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _offline?.syncStatus.removeListener(_reload);
    super.dispose();
  }
}
