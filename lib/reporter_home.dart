import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'campus_issue_map.dart';
import 'campus_reports.dart';
import 'report_detail.dart';
import 'report_form.dart';
import 'reporter_repository.dart';
import 'tarumt_campus.dart';

class ReporterHome extends StatefulWidget {
  const ReporterHome({
    super.key,
    required this.campus,
    required this.repository,
    required this.reporter,
    required this.onSignOut,
  });

  final TarumtCampus campus;
  final ReporterRepository repository;
  final Reporter reporter;
  final VoidCallback onSignOut;

  @override
  State<ReporterHome> createState() => _ReporterHomeState();
}

class _ReporterHomeState extends State<ReporterHome> {
  List<CampusReport> _reports = [];
  String? _error;
  int _tab = 0;
  int _request = 0;
  int _mapVersion = 0;
  LatLng? _mapPoint;
  bool _initialLoading = true;
  Timer? _poll;

  static const _titles = [
    'TAR UMT KL Campus',
    'My reports',
    'Updates',
    'Profile',
  ];

  @override
  void initState() {
    super.initState();
    _refresh();
    if (!widget.repository.isDemo) {
      _poll = Timer.periodic(const Duration(seconds: 30), (_) {
        if (WidgetsBinding.instance.lifecycleState ==
            AppLifecycleState.resumed) {
          _refresh();
        }
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = ++_request;
    try {
      final reports = await widget.repository.reports();
      if (!mounted || request != _request) return;
      setState(() {
        _reports = reports;
        _error = null;
        _initialLoading = false;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _initialLoading = false;
        _error = error is ReporterException
            ? error.message
            : 'Could not refresh reports. Try again.';
      });
    }
  }

  Future<void> _newReport([LatLng? point, CampusVenue? venue]) async {
    final draft = await Navigator.push<ReportDraft>(
      context,
      MaterialPageRoute(
        builder: (context) => ReportForm(
          campus: widget.campus,
          repository: widget.repository,
          initialPoint: point,
          initialVenue: venue,
        ),
      ),
    );
    if (!mounted || draft == null) return;
    setState(() {
      if (!_reports.any((report) => report.draft.id == draft.id)) {
        _reports = [
          CampusReport(draft, [
            (status: ReportStatus.pending, date: DateTime.now(), note: null),
          ]),
          ..._reports,
        ];
      }
      _tab = 1;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report submitted. Status is Pending.')),
    );
    await _refresh();
  }

  Future<void> _openReport(CampusReport report) async {
    final point = await Navigator.push<LatLng>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ReportDetail(report: report, repository: widget.repository),
      ),
    );
    if (!mounted) return;
    if (point != null) {
      setState(() {
        _mapPoint = point;
        _mapVersion++;
        _tab = 0;
      });
    }
    await _refresh();
  }

  Widget _listPage({required bool updates}) {
    if (_initialLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final activity = [
      for (final report in _reports)
        for (final update in report.updates) (report: report, update: update),
    ]..sort((a, b) => b.update.date.compareTo(a.update.date));
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
        children: [
          if (_reports.isEmpty)
            ListTile(
              title: Text(
                updates ? 'No report updates yet' : 'No facility reports yet',
              ),
              subtitle: Text(
                updates
                    ? 'Status changes will appear here.'
                    : 'Create a report from this tab or mark a location on the map.',
              ),
            ),
          if (updates)
            for (final (:report, :update) in activity)
              ListTile(
                leading: Icon(statusIcon(update.status)),
                title: Text('${update.status.label} · ${report.draft.title}'),
                subtitle: Text(
                  [reportDate(context, update.date), ?update.note].join('\n'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openReport(report),
              )
          else
            for (final report in _reports)
              ListTile(
                leading: Icon(statusIcon(report.status)),
                title: Text(report.draft.title),
                subtitle: Text(
                  '${report.draft.venue} · ${report.status.label}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _openReport(report),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_titles[_tab]),
      actions: [
        if (_tab != 3)
          IconButton(
            onPressed: _refresh,
            tooltip: 'Refresh reports',
            icon: const Icon(Icons.refresh),
          ),
      ],
    ),
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          if (_error case final error?)
            MaterialBanner(
              content: Text(error),
              actions: [
                TextButton(onPressed: _refresh, child: const Text('Retry')),
              ],
            ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              sizing: StackFit.expand,
              children: [
                CampusIssueMap(
                  key: ValueKey(_mapVersion),
                  campus: widget.campus,
                  reports: _reports,
                  initialPoint: _mapPoint,
                  onReportHere: _newReport,
                  onOpenReport: _openReport,
                ),
                _listPage(updates: false),
                _listPage(updates: true),
                ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      widget.reporter.email,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(
                      widget.reporter.role == ReporterRole.student
                          ? 'Student'
                          : 'Staff',
                    ),
                    if (widget.repository.isDemo)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          'Demo mode · Reports and feedback are saved on this device.',
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: widget.onSignOut,
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
    floatingActionButton: _tab == 1
        ? FloatingActionButton.extended(
            onPressed: _newReport,
            icon: const Icon(Icons.add),
            label: const Text('New report'),
          )
        : null,
    bottomNavigationBar: NavigationBar(
      selectedIndex: _tab,
      onDestinationSelected: (index) {
        FocusScope.of(context).unfocus();
        setState(() => _tab = index);
      },
      destinations: const [
        NavigationDestination(icon: Icon(Icons.map_outlined), label: 'Map'),
        NavigationDestination(
          icon: Icon(Icons.assignment_outlined),
          label: 'Reports',
        ),
        NavigationDestination(
          icon: Icon(Icons.notifications_outlined),
          label: 'Updates',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    ),
  );
}
