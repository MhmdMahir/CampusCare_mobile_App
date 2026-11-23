import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import 'campus_issue_map.dart';
import 'campus_reports.dart';
import 'report_detail.dart';
import 'report_form.dart';
import 'reporter_design.dart';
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
  final _reports = ValueNotifier<List<CampusReport>>([]);
  final _search = TextEditingController();
  ReportStatus? _filter;
  String? _error;
  int _tab = 0;
  int _request = 0;
  bool _initialLoading = true;
  Timer? _poll;

  String get _role =>
      widget.reporter.role == ReporterRole.student ? 'Student' : 'Staff';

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
    _reports.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = ++_request;
    try {
      final reports = await widget.repository.reports();
      if (!mounted || request != _request) return;
      setState(() {
        _reports.value = reports;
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

  void _selectTab(int index) {
    FocusScope.of(context).unfocus();
    setState(() => _tab = index);
  }

  Future<ReportSubmission?> _newReport([
    LatLng? point,
    CampusVenue? venue,
  ]) async {
    final result = await Navigator.push<ReportSubmission>(
      context,
      MaterialPageRoute(
        builder: (_) => ReportForm(
          campus: widget.campus,
          repository: widget.repository,
          initialPoint: point,
          initialVenue: venue,
        ),
      ),
    );
    if (!mounted || result == null) return null;
    final draft = result.draft;
    setState(() {
      if (!_reports.value.any((report) => report.draft.id == draft.id)) {
        _reports.value = [
          CampusReport(draft, [
            (status: ReportStatus.pending, date: DateTime.now(), note: null),
          ]),
          ..._reports.value,
        ];
      }
      if (result.destination == ReportDetailAction.reports) {
        _filter = null;
        _search.clear();
      }
      _tab = result.destination == ReportDetailAction.reports ? 1 : 0;
    });
    _refresh();
    return result;
  }

  Future<ReportDetailAction?> _reportDetails(
    CampusReport report, {
    bool fromMap = false,
  }) => Navigator.push<ReportDetailAction>(
    context,
    MaterialPageRoute(
      builder: (_) => ReportDetail(
        report: report,
        repository: widget.repository,
        fromMap: fromMap,
      ),
    ),
  );

  Future<void> _openReport(CampusReport report) async {
    final action = await _reportDetails(report);
    if (!mounted) return;
    if (action == ReportDetailAction.map) {
      await _showMap(report.draft.point);
    } else if (action == ReportDetailAction.reports) {
      _selectTab(1);
    }
    await _refresh();
  }

  Future<void> _showMap([LatLng? initialPoint]) async {
    final mapKey = ValueNotifier(0);
    var point = initialPoint;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (mapContext) => Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(
              context,
            ).colorScheme.copyWith(primary: campusBlue),
          ),
          child: Scaffold(
            appBar: reporterHeader(
              'Campus Issue Map',
              'TAR UMT Kuala Lumpur',
              onBack: () => Navigator.maybePop(mapContext),
              actions: [
                IconButton(
                  tooltip: 'Refresh reports',
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            body: SafeArea(
              child: ValueListenableBuilder(
                valueListenable: _reports,
                builder: (_, reports, _) => ValueListenableBuilder(
                  valueListenable: mapKey,
                  builder: (_, version, _) => CampusIssueMap(
                    key: ValueKey(version),
                    campus: widget.campus,
                    initialPoint: point,
                    reports: reports,
                    onReportHere: (location, venue) async {
                      final submitted = await _newReport(location, venue);
                      if (!mapContext.mounted || submitted == null) return;
                      if (submitted.destination == ReportDetailAction.map) {
                        point = submitted.draft.point;
                        mapKey.value++;
                      } else {
                        Navigator.pop(mapContext);
                      }
                    },
                    onOpenReport: (report) async {
                      final action = await _reportDetails(
                        report,
                        fromMap: true,
                      );
                      if (!mapContext.mounted) return;
                      if (action == ReportDetailAction.reports) {
                        _selectTab(1);
                        Navigator.pop(mapContext);
                      } else if (action == ReportDetailAction.map) {
                        point = report.draft.point;
                        mapKey.value++;
                      }
                      _refresh();
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    mapKey.dispose();
  }

  Future<void> _createFromTabs() async {
    final result = await _newReport();
    if (mounted && result?.destination == ReportDetailAction.map) {
      await _showMap(result!.draft.point);
    }
  }

  void _openUpdates() {
    Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: reporterHeader(
            'Notifications',
            'Updates on your reports',
            onBack: () => Navigator.maybePop(context),
          ),
          body: SafeArea(
            child: ValueListenableBuilder(
              valueListenable: _reports,
              builder: (_, reports, _) {
                final activity = [
                  for (final report in reports)
                    for (final update in report.updates)
                      (report: report, update: update),
                ]..sort((a, b) => b.update.date.compareTo(a.update.date));
                return RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: [
                      if (activity.isEmpty)
                        const ReporterCard(
                          child: Text('Status changes will appear here.'),
                        ),
                      for (final (:report, :update) in activity)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: ReporterCard(
                            onTap: () async {
                              final action = await _reportDetails(report);
                              if (!context.mounted) return;
                              if (action != null) {
                                Navigator.pop(context);
                                if (action == ReportDetailAction.reports) {
                                  _selectTab(1);
                                } else {
                                  _showMap(report.draft.point);
                                }
                              }
                              _refresh();
                            },
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(statusIcon(update.status)),
                              title: Text(
                                '${update.status.label} · ${report.draft.title}',
                              ),
                              subtitle: Text(
                                [
                                  reportDate(context, update.date),
                                  ?update.note,
                                ].join('\n'),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _reportCard(CampusReport report, {bool compact = false}) {
    final caption = compact
        ? '${reportReference(report.draft.id)} · ${report.draft.venue}'
        : '${reportReference(report.draft.id)} · ${MaterialLocalizations.of(context).formatMediumDate(report.updates.first.date.toLocal())}';
    return ReporterCard(
      onTap: () => _openReport(report),
      padding: compact
          ? const EdgeInsets.all(15)
          : const EdgeInsets.fromLTRB(15, 13, 15, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          if (compact)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    report.draft.title,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                StatusPill(report.status),
              ],
            )
          else
            Text(
              report.draft.title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 16,
                height: 1.2,
              ),
            ),
          Text(caption, style: reporterCaption),
          if (!compact) StatusPill(report.status),
        ],
      ),
    );
  }

  Widget _home() => RefreshIndicator(
    onRefresh: _refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      children: [
        ReporterCard(
          color: reporterPrimary,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              const Text(
                'Something needs fixing?',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
              const Text(
                'Help make our campus safer and better. Send a report in just a few steps.',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.25,
                ),
              ),
              FilledButton.icon(
                onPressed: _createFromTabs,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: reporterPrimary,
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Create a report'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(child: Text('Your reports', style: reporterTitle)),
            TextButton(
              onPressed: () => _selectTab(1),
              child: const Text('View all'),
            ),
          ],
        ),
        if (_initialLoading) const LinearProgressIndicator(),
        if (!_initialLoading && _reports.value.isEmpty)
          const ReporterCard(
            child: Text('Your submitted reports will appear here.'),
          ),
        for (final report in _reports.value.take(2))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _reportCard(report, compact: true),
          ),
        const SizedBox(height: 12),
        const Text('How it works', style: reporterTitle),
        const SizedBox(height: 10),
        const ReporterCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Text(
                '1  Report an issue',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              Wrap(
                spacing: 16,
                children: [
                  Text('2  Follow progress', style: reporterCaption),
                  Text('3  Get notified', style: reporterCaption),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _myReports() {
    final query = _search.text.trim().toLowerCase();
    final visible = _reports.value.where((report) {
      final draft = report.draft;
      return (_filter == null || _filter == report.status) &&
          [
            draft.title,
            draft.venue,
            draft.category,
            reportReference(draft.id),
          ].any((value) => value.toLowerCase().contains(query));
    }).toList();
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'Search your reports',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.close),
                    ),
              border: const OutlineInputBorder(
                borderRadius: BorderRadius.all(Radius.circular(28)),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 9),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 6,
              children: [
                for (final status in [
                  null,
                  ReportStatus.pending,
                  ReportStatus.inProgress,
                  ReportStatus.resolved,
                  ReportStatus.invalid,
                ])
                  ChoiceChip(
                    label: Text(status?.label ?? 'All'),
                    selected: status == _filter,
                    onSelected: (_) => setState(() => _filter = status),
                    backgroundColor: status == null
                        ? reporterTint
                        : statusColors(status).$1,
                    selectedColor: reporterPrimary,
                    labelStyle: TextStyle(
                      fontSize: 11,
                      color: status == _filter
                          ? Colors.white
                          : status == null
                          ? reporterPrimary
                          : statusColors(status).$2,
                    ),
                    visualDensity: VisualDensity.compact,
                    side: BorderSide.none,
                    showCheckmark: false,
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (_initialLoading) const LinearProgressIndicator(),
          if (!_initialLoading && visible.isEmpty)
            const ReporterCard(child: Text('No matching reports')),
          for (final report in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: _reportCard(report),
            ),
        ],
      ),
    );
  }

  void _personalInfo() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Personal information'),
        content: Text('${widget.reporter.email}\n$_role · TARUMT'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _help() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Help and support'),
        content: const Text(
          'Describe facility issues with a campus venue or a map pin. Check My reports for progress. For account help, contact your campus administrator.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _profile() => CustomScrollView(
    slivers: [
      SliverFillRemaining(
        hasScrollBody: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReporterCard(
                child: Row(
                  spacing: 16,
                  children: [
                    CircleAvatar(
                      radius: 34,
                      backgroundColor: reporterTint,
                      child: Text(
                        _role[0],
                        style: const TextStyle(
                          fontSize: 32,
                          color: reporterPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 5,
                        children: [
                          const Text('Campus user', style: reporterTitle),
                          Text('$_role · TARUMT', style: reporterCaption),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Text('Account', style: reporterTitle),
              const SizedBox(height: 14),
              ReporterCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  children: [
                    ListTile(
                      title: const Text('Personal information'),
                      onTap: _personalInfo,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Notifications'),
                      onTap: _openUpdates,
                    ),
                    const Divider(height: 1),
                    ListTile(
                      title: const Text('Help and support'),
                      onTap: _help,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 32),
              const Spacer(),
              FilledButton.tonal(
                onPressed: widget.onSignOut,
                child: const Text('Log out'),
              ),
            ],
          ),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (_tab) {
      1 => ('My reports', 'Track all the issues you reported'),
      3 => ('My profile', 'Account and notification preferences'),
      _ => ('CampusCare', 'Welcome, $_role'),
    };
    return Scaffold(
      appBar: reporterHeader(
        title,
        subtitle,
        actions: [
          if (_tab != 3)
            IconButton(
              tooltip: 'Campus Issue Map',
              icon: const Icon(Icons.map_outlined),
              onPressed: _showMap,
            ),
          if (_tab != 3)
            IconButton(
              tooltip: 'Notifications',
              icon: const Icon(Icons.notifications_outlined),
              onPressed: _openUpdates,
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
                index: _tab == 3 ? 2 : _tab,
                sizing: StackFit.expand,
                children: [_home(), _myReports(), _profile()],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) {
          if (index == 2) {
            _createFromTabs();
          } else {
            _selectTab(index);
          }
        },
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), label: 'Home'),
          NavigationDestination(
            icon: Icon(Icons.list_alt_outlined),
            label: 'Reports',
          ),
          NavigationDestination(icon: Icon(Icons.add), label: 'New report'),
          NavigationDestination(
            icon: Icon(Icons.account_circle_outlined),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
