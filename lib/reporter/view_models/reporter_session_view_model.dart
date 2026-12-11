import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/campus_reports.dart';
import '../repositories/offline_reporter_repository.dart';
import '../services/reporter_repository.dart';

class ReporterSessionViewModel extends ChangeNotifier {
  ReporterSessionViewModel(this._repository) {
    if (_repository case final OfflineReporterRepository offline) {
      _offline = offline;
      offline.account.addListener(_accountChanged);
      offline.syncStatus.addListener(_syncChanged);
      unawaited(_restore());
    }
  }

  final ReporterRepository _repository;
  OfflineReporterRepository? _offline;
  Reporter? reporter;
  String? error;
  bool loading = false;
  bool restoring = false;
  bool _disposed = false;

  Future<void> _restore() async {
    restoring = true;
    try {
      await _offline!.restore();
    } catch (_) {
      error = 'Could not restore your saved session. Sign in again.';
    } finally {
      restoring = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _accountChanged() {
    reporter = _offline!.account.value;
    notifyListeners();
  }

  void _syncChanged() {
    if (reporter != null) return;
    final message = _offline!.syncStatus.value.error;
    if (message == null || message == error) return;
    error = message;
    if (!_disposed) notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    if (loading) return;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email.trim()) ||
        password.trim().isEmpty) {
      error = 'Enter a valid campus email and your password.';
      notifyListeners();
      return;
    }
    error = null;
    loading = true;
    notifyListeners();
    try {
      reporter = await _repository.signIn(
        email: email.trim(),
        password: password,
      );
    } catch (failure) {
      error = failure is ReporterException
          ? failure.message
          : 'Could not connect. Check your connection and try again.';
    } finally {
      loading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> signOut() async {
    if (_offline case final offline?) {
      loading = true;
      error = null;
      notifyListeners();
      try {
        await offline.endSession();
      } catch (_) {
        error =
            'Could not remove the saved session. Retry signing out before closing the app.';
      } finally {
        loading = false;
        if (!_disposed) notifyListeners();
      }
    } else {
      _repository.signOut();
      reporter = null;
      error = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _offline?.account.removeListener(_accountChanged);
    _offline?.syncStatus.removeListener(_syncChanged);
    super.dispose();
  }
}
