import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:latlong2/latlong.dart';

import '../models/campus_reports.dart';
import '../models/tarumt_campus.dart';
import '../widgets/reporter_design.dart';

class CampusIssueMap extends StatefulWidget {
  const CampusIssueMap({
    super.key,
    required this.campus,
    this.reports = const [],
    this.initialPoint,
    this.pickOnly = false,
    this.onReportHere,
    this.canReportAtPin = true,
    this.onOpenReport,
  });

  final TarumtCampus campus;
  final List<CampusReport> reports;
  final LatLng? initialPoint;
  final bool pickOnly;
  final void Function(LatLng?, CampusVenue?)? onReportHere;
  final bool canReportAtPin;
  final ValueChanged<CampusReport>? onOpenReport;

  @override
  State<CampusIssueMap> createState() => _CampusIssueMapState();
}

class _CampusIssueMapState extends State<CampusIssueMap> {
  final _map = MapController();
  final _search = TextEditingController();
  CampusVenue? _venue;
  LatLng? _point;
  LatLng? _selectedIssue;
  ReportStatus? _filter;
  bool _ready = false;

  TarumtCampus get _campus => widget.campus;

  @override
  void initState() {
    super.initState();
    _point = widget.initialPoint;
  }

  @override
  void dispose() {
    _map.dispose();
    _search.dispose();
    super.dispose();
  }

  void _pick(LatLng point, [CampusVenue? venue]) {
    if (!_campus.contains(point)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _point = point;
      _selectedIssue = null;
      _venue = venue;
      _search.clear();
    });
  }

  void _showVenue(CampusVenue venue) {
    _pick(venue.point, venue);
    if (_ready) _map.move(venue.point, 18.5);
  }

  String _groupName(LatLng point, List<CampusReport> reports) =>
      _campus.venues.where((venue) => venue.point == point).firstOrNull?.name ??
      reports.first.draft.venue;

  Future<void> _showReports(String venue, List<CampusReport> reports) async {
    final selected = await Navigator.push<CampusReport>(
      context,
      MaterialPageRoute(
        builder: (_) => _VenueReports(venue: venue, reports: reports),
      ),
    );
    if (mounted && selected != null) widget.onOpenReport?.call(selected);
  }

  Future<void> _showFilters() async {
    var status = _filter;
    final result = await showModalBottomSheet<({ReportStatus? status})>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                const Text('Filter visible issues', style: reporterTitle),
                const Text('Report status', style: reporterCaption),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final option in [null, ...ReportStatus.values])
                      ChoiceChip(
                        label: Text(option?.label ?? 'All'),
                        selected: status == option,
                        onSelected: (_) => update(() => status = option),
                      ),
                  ],
                ),
                const Text(
                  'Each pin groups reports at the same campus location.',
                  style: reporterCaption,
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(context, (status: status)),
                  child: const Text('Apply filters'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (mounted && result != null) setState(() => _filter = result.status);
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final venues = _campus.venues.where(
      (venue) => venue.name.toLowerCase().contains(query),
    );
    final groups = <LatLng, List<CampusReport>>{};
    for (final report in widget.reports) {
      if ((_filter == null || report.status == _filter) &&
          _campus.contains(report.draft.point)) {
        groups.putIfAbsent(report.draft.point, () => []).add(report);
      }
    }

    final selectedReports = groups[_selectedIssue];
    final issueVenue = selectedReports == null
        ? null
        : _groupName(_selectedIssue!, selectedReports);
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _map,
                options: MapOptions(
                  initialCenter: _campus.clamp(_point ?? _campus.bounds.center),
                  initialZoom: _point == null ? 17 : 18.5,
                  minZoom: 14.5,
                  maxZoom: 21,
                  cameraConstraint: CampusCameraConstraint(_campus),
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                  ),
                  backgroundColor: const Color(0xffedf2ee),
                  onMapReady: () => _ready = true,
                  onTap: (_, point) => _pick(point),
                ),
                children: [
                  _CampusGeography(_campus),
                  _VenueLabels(_campus, onTap: _showVenue),
                  MarkerLayer(
                    markers: [
                      for (final entry in groups.entries)
                        Marker(
                          point: entry.key,
                          width: 48,
                          height: 51,
                          alignment: Alignment.topCenter,
                          child: _IssuePin(
                            count: entry.value.length,
                            label: _groupName(entry.key, entry.value),
                            onTap: () =>
                                setState(() => _selectedIssue = entry.key),
                          ),
                        ),
                      if (_point case final point?
                          when !groups.containsKey(point))
                        Marker(
                          point: point,
                          width: 38,
                          height: 42,
                          alignment: Alignment.topCenter,
                          child: const IgnorePointer(
                            child: Icon(
                              Icons.place,
                              size: 36,
                              color: Color(0xffb33146),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              Positioned(
                top: 4,
                left: 0,
                right: 0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                      child: TextField(
                        controller: _search,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) {
                          if (venues.firstOrNull case final venue?
                              when query.isNotEmpty) {
                            _showVenue(venue);
                          }
                        },
                        decoration: InputDecoration(
                          hintText: 'Search blocks or campus locations',
                          hintStyle: const TextStyle(fontSize: 13),
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () => setState(_search.clear),
                                  icon: const Icon(Icons.clear),
                                ),
                          border: const OutlineInputBorder(
                            borderRadius: BorderRadius.all(Radius.circular(28)),
                            borderSide: BorderSide.none,
                          ),
                          isDense: true,
                        ),
                      ),
                    ),
                    if (!widget.pickOnly)
                      Row(
                        children: [
                          Expanded(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              padding: const EdgeInsets.fromLTRB(16, 0, 8, 6),
                              child: Row(
                                spacing: 8,
                                children: [
                                  for (final status in [
                                    null,
                                    ReportStatus.pending,
                                    ReportStatus.inProgress,
                                    if (_filter == ReportStatus.resolved ||
                                        _filter == ReportStatus.invalid)
                                      _filter,
                                  ])
                                    ChoiceChip(
                                      label: Text(status?.label ?? 'All'),
                                      selected: _filter == status,
                                      selectedColor: campusBlue,
                                      backgroundColor: Colors.white,
                                      side: BorderSide.none,
                                      showCheckmark: false,
                                      labelStyle: TextStyle(
                                        fontSize: 12,
                                        color: _filter == status
                                            ? Colors.white
                                            : reporterInk,
                                      ),
                                      onSelected: (_) =>
                                          setState(() => _filter = status),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: IconButton.filledTonal(
                              tooltip: 'Filter issue markers',
                              onPressed: _showFilters,
                              icon: const Icon(Icons.tune, size: 20),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
              Positioned(
                top: widget.pickOnly ? 62 : 107,
                right: 10,
                child: Card(
                  child: Column(
                    children: [
                      IconButton(
                        tooltip: 'Fit entire campus',
                        onPressed: () {
                          if (_ready) {
                            _map.fitCamera(
                              CameraFit.bounds(
                                bounds: _campus.bounds,
                                minZoom: 14.5,
                                padding: const EdgeInsets.all(20),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.fit_screen),
                      ),
                      IconButton(
                        tooltip: 'Zoom in',
                        onPressed: () => _zoom(1),
                        icon: const Icon(Icons.add),
                      ),
                      IconButton(
                        tooltip: 'Zoom out',
                        onPressed: () => _zoom(-1),
                        icon: const Icon(Icons.remove),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                bottom: 2,
                right: 5,
                child: Material(
                  color: Colors.white,
                  child: InkWell(
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: 'TAR UMT KL Campus map',
                      children: const [
                        SelectableText(
                          '© OpenStreetMap contributors. Open Database License (ODbL).\nhttps://www.openstreetmap.org/copyright',
                        ),
                      ],
                    ),
                    child: const Padding(
                      padding: EdgeInsets.all(4),
                      child: Text(
                        '© OpenStreetMap contributors',
                        style: TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                ),
              ),
              if (selectedReports != null &&
                  issueVenue != null &&
                  query.isEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 26,
                  child: ReporterCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(
                              child: Text(issueVenue, style: reporterTitle),
                            ),
                            Text(
                              '${selectedReports.length} ${selectedReports.length == 1 ? 'report' : 'reports'}',
                              style: const TextStyle(color: campusBlue),
                            ),
                            IconButton(
                              tooltip: 'Close selected venue',
                              onPressed: () =>
                                  setState(() => _selectedIssue = null),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const Text(
                          'Issues reported at this campus location',
                          style: reporterCaption,
                        ),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final status
                                in selectedReports
                                    .map((report) => report.status)
                                    .toSet())
                              StatusPill(status, uppercase: false),
                          ],
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: campusBlue,
                          ),
                          onPressed: () =>
                              _showReports(issueVenue, selectedReports),
                          child: Text('View $issueVenue reports'),
                        ),
                      ],
                    ),
                  ),
                ),
              if (query.isNotEmpty)
                Positioned(
                  top: 57,
                  left: 12,
                  right: 12,
                  child: Card(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (venues.isEmpty)
                          const ListTile(
                            title: Text('No matching campus venues'),
                          ),
                        for (final venue in venues.take(3))
                          ListTile(
                            dense: true,
                            leading: const Icon(Icons.location_on_outlined),
                            title: Text(venue.name),
                            onTap: () => _showVenue(venue),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Row(
            spacing: 10,
            children: [
              Expanded(
                child: Text(
                  _venue?.name ??
                      (_point == null
                          ? 'Tap inside the campus to choose a location'
                          : 'Campus location selected'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (widget.pickOnly)
                FilledButton(
                  onPressed: _point == null
                      ? null
                      : () => Navigator.pop(context, (
                          point: _point!,
                          venue: _venue,
                        )),
                  child: const Text('Use this location'),
                )
              else
                FilledButton(
                  onPressed: () => widget.onReportHere?.call(_point, _venue),
                  child: Text(
                    _point == null || !widget.canReportAtPin
                        ? 'New report'
                        : 'Report here',
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _zoom(double amount) {
    if (_ready) _map.move(_map.camera.center, _map.camera.zoom + amount);
  }
}

class _CampusGeography extends StatelessWidget {
  const _CampusGeography(this.campus);
  final TarumtCampus campus;

  Color _areaColor(String kind) => switch (kind) {
    'building' => const Color(0xffd8d9df),
    'green' => const Color(0xffcde6c9),
    'sports' => const Color(0xffa9d1ba),
    'parking' => const Color(0xffe5e0d7),
    _ => const Color(0xffa5cfe7),
  };

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PolygonLayer(
          polygons: [
            Polygon(points: campus.boundary, color: const Color(0xffe3eddc)),
            for (final area in campus.areas.where(
              (area) => area.kind != 'building',
            ))
              Polygon(points: area.points, color: _areaColor(area.kind)),
          ],
        ),
        PolylineLayer(
          polylines: [
            for (final line in campus.paths.where(
              (line) => line.kind == 'road',
            ))
              Polyline(
                points: line.points,
                strokeWidth: 6,
                color: const Color(0xffc6c8c2),
              ),
            for (final line in campus.paths)
              Polyline(
                points: line.points,
                strokeWidth: line.kind == 'road' ? 4 : 1.5,
                color: line.kind == 'road'
                    ? Colors.white
                    : const Color(0xffa9a495),
              ),
          ],
        ),
        PolygonLayer(
          polygons: [
            for (final area in campus.areas.where(
              (area) => area.kind == 'building',
            ))
              Polygon(
                points: area.points,
                color: _areaColor(area.kind),
                borderColor: const Color(0xffa8adba),
                borderStrokeWidth: 1,
              ),
          ],
        ),
        PolygonLayer(
          invertedFill: const Color(0xffedf2ee),
          polygonCulling: false,
          simplificationTolerance: 0,
          polygons: [
            Polygon(
              points: campus.boundary,
              borderColor: const Color(0xff557a61),
              borderStrokeWidth: 2,
            ),
          ],
        ),
      ],
    );
  }
}

class _VenueLabels extends StatelessWidget {
  const _VenueLabels(this.campus, {required this.onTap});
  final TarumtCampus campus;
  final ValueChanged<CampusVenue> onTap;

  static const _overviewVenues = {
    'way/545244087',
    'way/545244088',
    'way/1030849204',
    'way/562940562',
  };

  @override
  Widget build(BuildContext context) {
    final zoom = MapCamera.of(context).zoom;
    return MarkerLayer(
      markers: [
        for (final venue in campus.venues)
          if (zoom >= 18.4 || _overviewVenues.contains(venue.id))
            Marker(
              point: venue.point,
              width: 82,
              height: 30,
              child: GestureDetector(
                onTap: () => onTap(venue),
                child: Center(
                  child: Text(
                    venue.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: Color(0xff263b34),
                    ),
                  ),
                ),
              ),
            ),
      ],
    );
  }
}

class _IssuePin extends StatelessWidget {
  const _IssuePin({
    required this.count,
    required this.label,
    required this.onTap,
  });
  final int count;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$label, $count ${count == 1 ? 'report' : 'reports'}',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ExcludeSemantics(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            SvgPicture.asset('assets/map/pin.svg'),
            Positioned(
              top: 7.5,
              child: SvgPicture.asset('assets/map/pin_center.svg'),
            ),
            Positioned(
              top: 7.5,
              child: SizedBox(
                height: 23,
                child: Center(
                  child: Text(
                    '$count',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xff0875be),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _VenueReports extends StatefulWidget {
  const _VenueReports({required this.venue, required this.reports});
  final String venue;
  final List<CampusReport> reports;
  @override
  State<_VenueReports> createState() => _VenueReportsState();
}

class _VenueReportsState extends State<_VenueReports> {
  String _query = '';
  ReportStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final visible = widget.reports
        .where(
          (report) =>
              (_filter == null || report.status == _filter) &&
              [
                report.draft.title,
                report.draft.category,
                reportReference(report.draft.id),
              ].any((value) => value.toLowerCase().contains(_query)),
        )
        .toList();
    return Scaffold(
      appBar: reporterHeader(
        '${widget.venue} reports',
        '${widget.reports.length} ${widget.reports.length == 1 ? 'report' : 'reports'} · Campus location',
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              onChanged: (value) =>
                  setState(() => _query = value.trim().toLowerCase()),
              decoration: const InputDecoration(
                hintText: 'Search reports at this location',
                prefixIcon: Icon(Icons.search),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              children: [
                for (final status in [
                  null,
                  ...widget.reports.map((report) => report.status).toSet(),
                ])
                  ChoiceChip(
                    label: Text(status?.label ?? 'All'),
                    selected: _filter == status,
                    onSelected: (_) => setState(() => _filter = status),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (visible.isEmpty)
              const ReporterCard(child: Text('No matching reports')),
            for (final report in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: ReporterCard(
                  onTap: () => Navigator.pop(context, report),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 9,
                    children: [
                      Text(
                        report.draft.title,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text(
                        '${reportReference(report.draft.id)} · ${report.draft.category}',
                        style: reporterCaption,
                      ),
                      StatusPill(report.status, uppercase: false),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
