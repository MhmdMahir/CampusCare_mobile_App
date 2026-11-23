import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'campus_reports.dart';
import 'tarumt_campus.dart';

class CampusIssueMap extends StatefulWidget {
  const CampusIssueMap({
    super.key,
    required this.campus,
    this.reports = const [],
    this.initialPoint,
    this.pickOnly = false,
    this.onReportHere,
    this.onOpenReport,
  });

  final TarumtCampus campus;
  final List<CampusReport> reports;
  final LatLng? initialPoint;
  final bool pickOnly;
  final void Function(LatLng?, CampusVenue?)? onReportHere;
  final ValueChanged<CampusReport>? onOpenReport;

  @override
  State<CampusIssueMap> createState() => _CampusIssueMapState();
}

class _CampusIssueMapState extends State<CampusIssueMap> {
  final _map = MapController();
  final _search = TextEditingController();
  CampusVenue? _venue;
  LatLng? _point;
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
      _venue = venue;
      _search.clear();
    });
  }

  void _showVenue(CampusVenue venue) {
    _pick(venue.point, venue);
    if (_ready) _map.move(venue.point, 18.5);
  }

  void _showReports(List<CampusReport> reports) {
    if (reports.length == 1) {
      widget.onOpenReport?.call(reports.single);
      return;
    }
    showModalBottomSheet<CampusReport>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (final report in reports)
              ListTile(
                title: Text(report.draft.title),
                subtitle: Text(
                  '${report.draft.venue} · ${report.status.label}',
                ),
                onTap: () => Navigator.pop(context, report),
              ),
          ],
        ),
      ),
    ).then((selected) {
      if (mounted && selected != null) widget.onOpenReport?.call(selected);
    });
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) {
              if (venues.firstOrNull case final venue? when query.isNotEmpty) {
                _showVenue(venue);
              }
            },
            decoration: InputDecoration(
              hintText: 'Search campus venues',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      onPressed: () => setState(_search.clear),
                      icon: const Icon(Icons.clear),
                    ),
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        if (!widget.pickOnly)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              spacing: 8,
              children: [
                for (final status in [null, ...ReportStatus.values])
                  ChoiceChip(
                    label: Text(status?.label ?? 'All'),
                    selected: _filter == status,
                    onSelected: (_) => setState(() => _filter = status),
                  ),
              ],
            ),
          ),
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
                          height: 48,
                          child: _IssuePin(
                            count: entry.value.length,
                            label: entry.value.first.draft.venue,
                            onTap: () => _showReports(entry.value),
                          ),
                        ),
                      if (_point case final point?)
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
                top: 10,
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
              if (query.isNotEmpty)
                Positioned(
                  top: 0,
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
                  child: Text(_point == null ? 'New report' : 'Report here'),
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
    child: InkResponse(
      onTap: onTap,
      child: Align(
        alignment: Alignment.center,
        child: CircleAvatar(
          radius: 16,
          backgroundColor: campusBlue,
          foregroundColor: Colors.white,
          child: ExcludeSemantics(child: Text('$count')),
        ),
      ),
    ),
  );
}
