import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../models/campus_reports.dart';
import '../models/tarumt_campus.dart';
import '../models/pending_operation.dart';
import '../models/reporter_campus_map.dart';
import '../repositories/offline_reporter_repository.dart';
import '../services/reporter_repository.dart';
import '../view_models/reporter_home_view_model.dart';
import '../widgets/reporter_design.dart';
import 'campus_issue_map.dart';
import 'report_detail.dart';
import 'report_form.dart';

class ReporterHome extends StatefulWidget {
  const ReporterHome({
    super.key,
    required this.campus,
    required this.repository,
    required this.reporter,
    required this.onSignOut,
  });

  final TarumtCampus? campus;
  final ReporterRepository repository;
  final Reporter reporter;
  final VoidCallback onSignOut;

  @override
  State<ReporterHome> createState() => _ReporterHomeState();
}

class _ReporterHomeState extends State<ReporterHome> {
  final _search = TextEditingController();
  late final ReporterHomeViewModel _model;

  String get _role =>
      widget.reporter.role == ReporterRole.student ? 'Student' : 'Staff';

  @override
  void initState() {
    super.initState();
    _model = ReporterHomeViewModel(widget.repository);
  }

  @override
  void dispose() {
    _model.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _refresh() => _model.refresh();

  void _selectTab(int index) {
    FocusScope.of(context).unfocus();
    _model.selectTab(index);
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
          canShowOnMap: _containsMap,
        ),
      ),
    );
    if (!mounted || result == null) return null;
    final openReports = result.destination == ReportDetailAction.reports;
    if (openReports) _search.clear();
    _model.reportSubmitted(result.draft, openReports: openReports);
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
        hasCampusMap: _containsMap(report.draft.point),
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

  bool _containsMap(LatLng? point) =>
      point != null &&
      ((widget.campus?.contains(point) ?? false) ||
          _model.maps.any((entry) => entry.map?.contains(point) ?? false));

  Future<void> _showMap([LatLng? initialPoint]) async {
    if (widget.campus == null) {
      await _showAssignedMap(initialPoint);
      return;
    }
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
              child: ListenableBuilder(
                listenable: _model,
                builder: (_, _) => ValueListenableBuilder(
                  valueListenable: mapKey,
                  builder: (_, version, _) => CampusIssueMap(
                    key: ValueKey(version),
                    campus: widget.campus!,
                    initialPoint: point,
                    reports: _model.reports,
                    canReportAtPin: widget.repository.isDemo,
                    onReportHere: (location, venue) async {
                      final submitted = widget.repository.isDemo
                          ? await _newReport(location, venue)
                          : await _newReport();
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

  Future<void> _showAssignedMap(LatLng? initialPoint) async {
    var point = initialPoint;
    String? selectionId;
    var version = 0;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (mapContext) => ListenableBuilder(
          listenable: _model,
          builder: (_, _) => StatefulBuilder(
            builder: (_, update) {
              final maps = _model.maps;
              final selected =
                  maps.where((entry) => entry.id == selectionId).firstOrNull ??
                  maps
                      .where(
                        (entry) =>
                            point != null &&
                            (entry.map?.contains(point!) ?? false),
                      )
                      .firstOrNull ??
                  maps.firstOrNull;
              return Scaffold(
                appBar: reporterHeader(
                  'Campus Issue Map',
                  selected?.name ?? 'Your assigned campuses',
                  onBack: () => Navigator.maybePop(mapContext),
                  actions: [
                    IconButton(
                      tooltip: 'Synchronize maps',
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                body: SafeArea(
                  child: Column(
                    children: [
                      if (maps.length > 1)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: DropdownButtonFormField<String>(
                            key: ValueKey(selected?.id),
                            initialValue: selected?.id,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Campus',
                            ),
                            items: [
                              for (final entry in maps)
                                DropdownMenuItem(
                                  value: entry.id,
                                  child: Text(entry.name),
                                ),
                            ],
                            onChanged: (value) => update(() {
                              selectionId = value;
                              point = null;
                            }),
                          ),
                        ),
                      if (widget.repository case OfflineReporterRepository(
                        directTables: true,
                      ))
                        const Padding(
                          padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
                          child: Text(
                            'Reference map. Venues appear as pins when they have saved coordinates.',
                            style: reporterCaption,
                          ),
                        ),
                      Expanded(
                        child: () {
                          if (selected?.map case final map?) {
                            return Theme(
                              data: Theme.of(mapContext).copyWith(
                                colorScheme: Theme.of(
                                  mapContext,
                                ).colorScheme.copyWith(primary: campusBlue),
                              ),
                              child: CampusIssueMap(
                                key: ValueKey((
                                  selected!.id,
                                  Object.hashAll(map.boundary),
                                  version,
                                )),
                                campus: map,
                                initialPoint:
                                    point != null && map.contains(point!)
                                    ? point
                                    : null,
                                reports: _model.reports,
                                canReportAtPin: false,
                                attribution: selected.attribution,
                                onReportHere: (_, _) async {
                                  final result = await _newReport();
                                  if (!mapContext.mounted || result == null) {
                                    return;
                                  }
                                  if (result.destination ==
                                      ReportDetailAction.map) {
                                    update(() {
                                      selectionId = null;
                                      point = result.draft.point;
                                      version++;
                                    });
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
                                    update(() {
                                      point = report.draft.point;
                                      version++;
                                    });
                                  }
                                },
                              ),
                            );
                          }
                          return _assignedVenues(selected);
                        }(),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _assignedVenues(ReporterCampusMap? campus) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      ReporterCard(
        child: Text(
          campus == null
              ? 'No assigned campuses are available. Connect and sync, or ask your campus administrator.'
              : 'A campus map is unavailable. Your assigned venues are listed below.',
        ),
      ),
      if (campus != null)
        for (final location in campus.locations)
          ListTile(
            leading: const Icon(Icons.place_outlined),
            title: Text('${location.block} · ${location.floor}'),
            subtitle: Text(location.room),
          ),
    ],
  );

  Future<void> _showSync() => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => ListenableBuilder(
      listenable: _model,
      builder: (_, _) {
        final status = _model.sync;
        final pending = status?.pending ?? const <PendingOperation>[];
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .64,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Synchronization', style: reporterTitle),
                if (status?.lastSync case final last?)
                  Text(
                    'Last synced ${MaterialLocalizations.of(sheetContext).formatShortDate(last.toLocal())} at '
                    '${MaterialLocalizations.of(sheetContext).formatTimeOfDay(TimeOfDay.fromDateTime(last.toLocal()))}',
                  ),
                if (status?.error case final error?)
                  Text(error, style: reporterCaption),
                if (pending.isEmpty)
                  const ListTile(title: Text('No queued changes')),
                for (final operation in pending)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: ReporterCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            operation.kind == SyncOperationKind.report
                                ? operation.draft.title
                                : 'Feedback · ${reportReference(operation.reportId)}',
                          ),
                          Text(
                            operation.error ?? 'Waiting to sync',
                            style: reporterCaption,
                          ),
                          if (operation.error != null)
                            Wrap(
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      _manageChange(operation, discard: false),
                                  child: const Text('Retry'),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      _manageChange(operation, discard: true),
                                  child: const Text('Discard'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: status?.syncing == true ? null : _refresh,
                  child: Text(
                    status?.syncing == true ? 'Syncing…' : 'Sync now',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );

  Future<void> _manageChange(
    PendingOperation operation, {
    required bool discard,
  }) async {
    if (discard) {
      final confirmed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (dialog) => AlertDialog(
          title: const Text('Discard this local change?'),
          content: const Text(
            'The unsent information will be removed from this device.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    try {
      if (discard) {
        await _model.discardChange(operation.key);
      } else {
        await _model.retryChange(operation.key);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update the local queue. Try again.'),
          ),
        );
      }
    }
  }

  Widget _syncBanner(ReporterSyncStatus status) {
    final pending = status.pending.length;
    final blocked = status.pending
        .where((operation) => operation.error != null)
        .length;
    final message = switch (status) {
      _ when !status.online =>
        pending == 0
            ? 'Offline · Showing saved data'
            : 'Offline · $pending waiting to sync',
      _ when status.syncing => 'Syncing…',
      _ when blocked > 0 => '$blocked changes need attention',
      _ when status.error != null => 'Could not sync · Showing saved data',
      _ when pending > 0 => '$pending waiting to sync',
      _ when status.lastSync == null => 'Waiting for first sync',
      _ => 'Up to date',
    };
    return Material(
      color: reporterTint,
      child: ListTile(
        dense: true,
        visualDensity: VisualDensity.compact,
        leading: Icon(
          status.online ? Icons.sync : Icons.cloud_off_outlined,
          color: reporterPrimary,
          size: 20,
        ),
        title: Text(message, style: reporterCaption),
        trailing: const Icon(Icons.chevron_right, color: reporterPrimary),
        onTap: _showSync,
      ),
    );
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
            child: ListenableBuilder(
              listenable: _model,
              builder: (_, _) {
                final reports = _model.reports;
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
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              const Text(
                'Something needs fixing?',
                style: TextStyle(
                  fontSize: 21,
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
                  minimumSize: const Size(178, 30),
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
        if (_model.initialLoading) const LinearProgressIndicator(),
        if (!_model.initialLoading && _model.reports.isEmpty)
          const ReporterCard(
            child: Text('Your submitted reports will appear here.'),
          ),
        for (final report in _model.reports.take(2))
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
    final query = _model.query;
    final visible = _model.reports.where((report) {
      final draft = report.draft;
      return (_model.filter == null || _model.filter == report.status) &&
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
            onChanged: _model.search,
            decoration: InputDecoration(
              hintText: 'Search your reports',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () {
                        _search.clear();
                        _model.search('');
                      },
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
                    selected: status == _model.filter,
                    onSelected: (_) => _model.selectFilter(status),
                    backgroundColor: status == null
                        ? reporterTint
                        : statusColors(status).$1,
                    selectedColor: reporterPrimary,
                    labelStyle: TextStyle(
                      fontSize: 11,
                      color: status == _model.filter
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
          if (_model.initialLoading) const LinearProgressIndicator(),
          if (!_model.initialLoading && visible.isEmpty)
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
      useRootNavigator: false,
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
      useRootNavigator: false,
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
  Widget build(BuildContext context) => ChangeNotifierProvider.value(
    value: _model,
    child: Consumer<ReporterHomeViewModel>(builder: (_, _, _) => _dashboard()),
  );

  Widget _dashboard() {
    final (title, subtitle) = switch (_model.tab) {
      1 => ('My reports', 'Track all the issues you reported'),
      3 => ('My profile', 'Account and notification preferences'),
      _ => ('CampusCare', 'Welcome, $_role'),
    };
    return Scaffold(
      appBar: reporterHeader(
        title,
        subtitle,
        actions: [
          if (_model.tab != 3)
            IconButton(
              tooltip: 'Campus Issue Map',
              icon: const Icon(Icons.map_outlined),
              onPressed: _showMap,
            ),
          if (_model.tab != 3)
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
            if (_model.sync case final status?) _syncBanner(status),
            if (_model.error case final error?)
              MaterialBanner(
                content: Text(error),
                actions: [
                  TextButton(onPressed: _refresh, child: const Text('Retry')),
                ],
              ),
            Expanded(
              child: IndexedStack(
                index: _model.tab == 3 ? 2 : _model.tab,
                sizing: StackFit.expand,
                children: [_home(), _myReports(), _profile()],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: reporterOutline)),
        ),
        child: NavigationBar(
          selectedIndex: _model.tab,
          onDestinationSelected: (index) {
            if (index == 2) {
              _createFromTabs();
            } else {
              _selectTab(index);
            }
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              label: 'Home',
            ),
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
      ),
    );
  }
}
