import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:latlong2/latlong.dart';

import 'campus_reports.dart';

const campusBlue = Color(0xff0b86d4);
const _ink = Color(0xff1f2937);
const _muted = Color(0xff66788b);
const _mapSize = Size(360, 617);
const _assets = 'assets/campus_map';
const _landmarks = [
  (name: 'Campus Green', position: Offset(8, 22), color: Color(0xff6a9970)),
  (name: 'Central Avenue', position: Offset(11, 228), color: Color(0xffa0adb4)),
  (name: 'Main Walkway', position: Offset(134, 365), color: Color(0xff849299)),
];
final _campusBounds = LatLngBounds(
  _mapPoint(Offset.zero),
  _mapPoint(_mapSize.bottomRight(Offset.zero)),
);
const _tabs = ['Home', 'Reports', 'Map', 'Profile'];
const _tabIcons = [
  Icons.home_outlined,
  Icons.list_alt_outlined,
  Icons.my_location,
  Icons.account_circle_outlined,
];

// CrsSimple uses 256 map pixels per coordinate unit at zoom zero.
LatLng _mapPoint(Offset offset) => LatLng(-offset.dy / 256, offset.dx / 256);

String _reportCount(int count) => '$count ${count == 1 ? 'report' : 'reports'}';

class CampusIssueMap extends StatefulWidget {
  const CampusIssueMap({super.key});

  @override
  State<CampusIssueMap> createState() => _CampusIssueMapState();
}

class _CampusIssueMapState extends State<CampusIssueMap> {
  final _search = TextEditingController();
  final _map = MapController();
  ReportStatus? _status;
  int _tab = 2;

  @override
  void dispose() {
    _search.dispose();
    _map.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    FocusScope.of(context).unfocus();
    setState(() => _tab = index);
  }

  String get _query => _search.text.trim().toLowerCase();

  ({String name, Offset position, Color color})? get _matchingLandmark {
    final query = _query;
    return _landmarks
        .where(
          (place) =>
              query.length >= 2 && place.name.toLowerCase().contains(query),
        )
        .firstOrNull;
  }

  Map<CampusBlock, List<CampusReport>> get _visibleReports {
    final query = _query;
    final searchingLandmark = _matchingLandmark != null;
    return {
      for (final block in campusBlocks)
        if (searchingLandmark || block.name.toLowerCase().contains(query))
          block: [
            for (final report in block.reports)
              if (_status == null || report.status == _status) report,
          ],
    }..removeWhere((_, reports) => reports.isEmpty);
  }

  void _showBlock(CampusBlock block, List<CampusReport> reports) {
    FocusScope.of(context).unfocus();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => SafeArea(
        top: false,
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          children: [
            Text(block.name, style: Theme.of(context).textTheme.headlineSmall),
            Text(
              _reportCount(reports.length),
              style: const TextStyle(color: _muted),
            ),
            const SizedBox(height: 12),
            for (final report in reports) _ReportTile(report: report),
          ],
        ),
      ),
    );
  }

  void _submitSearch(String _) {
    if (_query.isEmpty) return;
    final landmark = _matchingLandmark;
    final target = landmark == null
        ? _visibleReports.keys.firstOrNull?.pin
        : landmark.position.translate(45, 6);
    if (target != null) _map.move(_mapPoint(target), _map.camera.zoom);
  }

  @override
  Widget build(BuildContext context) {
    final reports = _visibleReports;
    final landmark = _matchingLandmark;
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tab != 0) _selectTab(0);
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _tab == 2
                    ? 78 + MediaQuery.textScalerOf(context).scale(11) - 11
                    : 56,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (_tab != 0)
                          IconButton(
                            tooltip: 'Back to Home',
                            onPressed: () => _selectTab(0),
                            icon: const Icon(Icons.chevron_left, color: _ink),
                          )
                        else
                          const SizedBox(width: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _tab == 2 ? 'Campus Issue Map' : _tabs[_tab],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w600,
                              color: _ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_tab == 2)
                      const Padding(
                        padding: EdgeInsets.only(left: 18, top: 4),
                        child: Text(
                          'Campus reports grouped by block',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: _muted, fontSize: 11),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  sizing: StackFit.expand,
                  children: [
                    Center(
                      child: FilledButton.icon(
                        onPressed: () => _selectTab(2),
                        icon: const Icon(Icons.map_outlined),
                        label: const Text('Open Campus Issue Map'),
                      ),
                    ),
                    ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final block in campusBlocks)
                          ExpansionTile(
                            title: Text(block.name),
                            subtitle: Text(_reportCount(block.reports.length)),
                            children: [
                              for (final report in block.reports)
                                _ReportTile(report: report),
                            ],
                          ),
                      ],
                    ),
                    _buildMap(reports, landmarkName: landmark?.name),
                    const Center(child: Text('No profile available')),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _CampusNavigation(
          selected: _tab,
          onSelected: _selectTab,
        ),
      ),
    );
  }

  Widget _buildMap(
    Map<CampusBlock, List<CampusReport>> reports, {
    required String? landmarkName,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Keep the upper pins clear of the filters on shorter displays.
            final topPadding = ((560 - constraints.maxHeight) / 2).clamp(
              0.0,
              constraints.maxHeight * 0.4,
            );
            return FlutterMap(
              mapController: _map,
              options: MapOptions(
                crs: const CrsSimple(),
                initialCenter: _campusBounds.center,
                initialCameraFit: CameraFit.bounds(
                  minZoom: -2,
                  bounds: _campusBounds,
                  padding: EdgeInsets.only(top: topPadding),
                ),
                minZoom: -2,
                maxZoom: 3,
                cameraConstraint: CameraConstraint.containCenter(
                  bounds: _campusBounds,
                ),
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                ),
                backgroundColor: const Color(0xffedf1ef),
              ),
              children: [
                const _CampusArt(),
                MarkerLayer(
                  markers: [
                    for (final MapEntry(key: block, value: items)
                        in reports.entries)
                      Marker(
                        point: _mapPoint(block.pin),
                        width: 48,
                        height: 51,
                        child: _ReportPin(
                          blockName: block.name,
                          count: items.length,
                          onTap: () => _showBlock(block, items),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
        Positioned(
          top: 9,
          left: 16,
          right: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: 47,
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  textInputAction: TextInputAction.search,
                  onSubmitted: _submitSearch,
                  onTapOutside: (_) => FocusScope.of(context).unfocus(),
                  style: const TextStyle(fontSize: 13, color: _ink),
                  decoration: InputDecoration(
                    hintText: 'Search blocks or campus locations',
                    hintStyle: const TextStyle(color: _muted),
                    prefixIcon: const Icon(
                      Icons.search,
                      size: 20,
                      color: _muted,
                    ),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.clear, size: 18),
                          ),
                    contentPadding: EdgeInsets.zero,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  for (final (status, flex) in [
                    (null, 74),
                    (ReportStatus.pending, 101),
                    (ReportStatus.inProgress, 132),
                  ])
                    Expanded(
                      flex: flex,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Center(child: Text(status?.label ?? 'All')),
                          selected: _status == status,
                          onSelected: (_) {
                            FocusScope.of(context).unfocus();
                            setState(() => _status = status);
                          },
                          labelStyle: TextStyle(
                            fontSize: 12,
                            color: _status == status ? Colors.white : _ink,
                          ),
                          selectedColor: campusBlue,
                          backgroundColor: Colors.white,
                          side: BorderSide.none,
                          showCheckmark: false,
                          shape: const StadiumBorder(),
                          padding: EdgeInsets.zero,
                          labelPadding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(17),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(15, 10, 15, 13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.my_location, size: 13, color: _ink),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Block-level reports',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: _ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    landmarkName != null
                        ? 'Search to center the map on $landmarkName'
                        : reports.isEmpty
                        ? 'No reports match your search or filter'
                        : 'Tap a blue pin to see reports for that block',
                    style: const TextStyle(fontSize: 12, color: _muted),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CampusArt extends StatelessWidget {
  const _CampusArt();

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final origin = camera.latLngToScreenOffset(_mapPoint(Offset.zero));
    final corner = camera.latLngToScreenOffset(
      _mapPoint(_mapSize.bottomRight(Offset.zero)),
    );
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: origin.dx,
          top: origin.dy,
          width: corner.dx - origin.dx,
          height: corner.dy - origin.dy,
          child: FittedBox(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: _mapSize.width,
              height: _mapSize.height,
              child: Stack(
                children: [
                  SvgPicture.asset('$_assets/campus.svg'),
                  for (final (:name, :position, :color) in _landmarks)
                    Positioned(
                      left: position.dx,
                      top: position.dy,
                      child: Text(
                        name.toUpperCase(),
                        style: TextStyle(
                          fontSize: 11,
                          color: color,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  for (final block in campusBlocks)
                    Positioned(
                      left: block.label.dx,
                      top: block.label.dy,
                      child: Text(
                        block.name,
                        style: const TextStyle(
                          color: _ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ReportPin extends StatelessWidget {
  const _ReportPin({
    required this.blockName,
    required this.count,
    required this.onTap,
  });

  final String blockName;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$blockName, ${_reportCount(count)}',
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: ExcludeSemantics(
          child: Stack(
            alignment: Alignment.topCenter,
            children: [
              SvgPicture.asset('$_assets/pin.svg'),
              Positioned(
                top: 7.5,
                child: SvgPicture.asset('$_assets/pin_center.svg'),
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
}

class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.report});

  final CampusReport report;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(report.title),
      subtitle: Text(report.status.label),
      leading: const Icon(Icons.assignment_outlined, color: campusBlue),
    );
  }
}

class _CampusNavigation extends StatelessWidget {
  const _CampusNavigation({required this.selected, required this.onSelected});

  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Color(0xffd9e2e8))),
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: [
                for (var index = 0; index < _tabs.length; index++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: selected == index,
                      child: InkWell(
                        onTap: () => onSelected(index),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              width: 60,
                              height: 26,
                              decoration: BoxDecoration(
                                color: selected == index
                                    ? const Color(0xffe6f3ff)
                                    : null,
                                borderRadius: BorderRadius.circular(15),
                              ),
                              child: Icon(
                                _tabIcons[index],
                                size: 20,
                                color: selected == index ? campusBlue : _muted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _tabs[index],
                              style: TextStyle(
                                color: selected == index ? campusBlue : _muted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
