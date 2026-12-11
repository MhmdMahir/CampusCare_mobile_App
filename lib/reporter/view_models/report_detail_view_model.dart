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

  Future<void> saveFeedback(ResolutionFeedback feedback) =>
      _repository.giveFeedback(report.draft.id, feedback);

  Future<void> feedbackSaved() => _read();

  @override
  void dispose() {
    _disposed = true;
    _offline?.syncStatus.removeListener(_reload);
    super.dispose();
  }
}

class FeedbackViewModel extends ChangeNotifier {
  FeedbackViewModel(this._save);
  final Future<void> Function(ResolutionFeedback) _save;
  int rating = 0;
  bool saving = false;
  String? error;
  bool _disposed = false;

  void selectRating(int value) {
    rating = value;
    notifyListeners();
  }

  Future<bool> submit(String comment) async {
    if (saving || rating < 1 || rating > 5) return false;
    saving = true;
    error = null;
    notifyListeners();
    try {
      await _save((rating: rating, comment: comment.trim()));
      return true;
    } catch (failure) {
      error = failure is ReporterException
          ? failure.message
          : 'Could not save feedback. Try again.';
      return false;
    } finally {
      saving = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
