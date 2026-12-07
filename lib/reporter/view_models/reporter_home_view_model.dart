import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/campus_reports.dart';
import '../services/reporter_repository.dart';

class ReporterHomeViewModel extends ChangeNotifier {
  ReporterHomeViewModel(this._repository) {
    refresh();
    if (!_repository.isDemo) {
      _poll = Timer.periodic(const Duration(seconds: 30), (_) {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          refresh();
        }
      });
    }
  }

  final ReporterRepository _repository;
  Timer? _poll;
  int _request = 0;
  bool _disposed = false;
  List<CampusReport> reports = const [];
  ReportStatus? filter;
  String query = '';
  String? error;
  int tab = 0;
  bool initialLoading = true;

  Future<void> refresh() async {
    final request = ++_request;
    try {
      final updated = await _repository.reports();
      if (_disposed || request != _request) return;
      reports = List.unmodifiable(updated);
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
    refresh();
  }

  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    super.dispose();
  }
}
