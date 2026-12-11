import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../repositories/admin_offline.dart';
import '../repositories/repositories.dart';

/// Shared bits reused across admin screens.

void push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

void showMessage(BuildContext context, String message) =>
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));

/// "20 Nov"
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

/// "19 Nov 2026"
String longDate(DateTime d) => '${shortDate(d)} ${d.year}';

/// "12 Nov 2026, 10:24"
String dateTime(DateTime d) =>
    '${longDate(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// Runs [load] (a repository call) and runs it again whenever data changes.
class DbBuilder<T> extends StatefulWidget {
  const DbBuilder({
    super.key,
    required this.load,
    required this.builder,
    this.pullToRefresh = false,
  });
  final Future<T> Function() load;

  /// Wraps the result in a [RefreshIndicator]: pulling down at the top of the
  /// list reloads it with a spinner at the top centre. The built child must
  /// be scrollable with AlwaysScrollableScrollPhysics so short lists can pull.
  final bool pullToRefresh;
  final Widget Function(BuildContext context, T data) builder;

  @override
  State<DbBuilder<T>> createState() => _DbBuilderState<T>();
}

class _DbBuilderState<T> extends State<DbBuilder<T>> {
  final _changes = Repos.changes;
  late Future<T> _future = widget.load();

  void _reload() => _refresh();

  Future<void> _pull() async {
    await AdminOffline.syncNow();
    if (mounted) await _refresh();
  }

  Future<void> _refresh() {
    final next = widget.load();
    setState(() {
      _future = next;
    });
    return next;
  }

  @override
  void initState() {
    super.initState();
    _changes.addListener(_reload);
  }

  @override
  void dispose() {
    _changes.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _future,
    builder: (context, snap) {
      if (snap.hasError) {
        return Center(child: Text('Could not load data: ${snap.error}'));
      }
      if (!snap.hasData) {
        return const Center(child: CircularProgressIndicator());
      }
      final child = widget.builder(context, snap.data as T);
      return widget.pullToRefresh
          ? RefreshIndicator(onRefresh: _pull, child: child)
          : child;
    },
  );
}

/// Grey rounded box with an image icon, used where the design shows a photo/logo slot.
class PhotoPlaceholder extends StatelessWidget {
  const PhotoPlaceholder({super.key, required this.label, this.height = 190});
  final String label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHighest,
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.image_outlined, color: scheme.outline),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(
                context,
              ).textTheme.labelMedium?.copyWith(color: scheme.outline),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Label ........ value" row with a bottom divider.
class DetailRow extends StatelessWidget {
  const DetailRow(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: theme.textTheme.titleSmall,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Delete “X”?" confirm dialog. Resolves true when the user taps Delete.
Future<bool> confirmDelete(
  BuildContext context,
  String name,
  String body,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete “$name”?'),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    ) ??
    false;

class OnlineOnly extends StatelessWidget {
  const OnlineOnly({super.key, required this.builder});

  final Widget Function(BuildContext context, bool online) builder;

  @override
  Widget build(BuildContext context) {
    final status = AdminOffline.status;
    if (status == null) return builder(context, true);
    return ValueListenableBuilder(
      valueListenable: status,
      builder: (context, value, _) => builder(context, value.online),
    );
  }
}

/// Footer buttons pinned to the bottom of a screen. Pass as Scaffold.bottomNavigationBar.
/// With [secondary] null, only the full-width filled button is shown.
class BottomActions extends StatelessWidget {
  const BottomActions({
    super.key,
    required this.primary,
    required this.onPrimary,
    this.secondary,
    this.onSecondary,
    this.onlineOnly = false,
  });
  final String primary;
  final VoidCallback? onPrimary;
  final String? secondary;
  final VoidCallback? onSecondary;
  final bool onlineOnly;

  @override
  Widget build(BuildContext context) => onlineOnly
      ? OnlineOnly(builder: (context, online) => _bar(online))
      : _bar(true);

  Widget _bar(bool online) {
    const size = Size.fromHeight(40);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (!online) const Text('You’re offline. Connect to continue.'),
            Row(
              spacing: 12,
              children: [
                if (secondary != null)
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(minimumSize: size),
                      onPressed: online ? onSecondary : null,
                      child: Text(secondary!),
                    ),
                  ),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(minimumSize: size),
                    onPressed: online ? onPrimary : null,
                    child: Text(primary),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Grey summary card at the top of forms ("R-0142 · Broken ceiling fan").
class SummaryCard extends StatelessWidget {
  const SummaryCard(this.title, this.subtitle, {super.key});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    child: ListTile(
      title: Text(title, style: Theme.of(context).textTheme.titleSmall),
      subtitle: Text(subtitle),
    ),
  );
}

/// Bold section heading inside a body ("Description", "Assignment"...).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

/// List row with title, subtitle and "status >" trailing.
class StatusTile extends StatelessWidget {
  const StatusTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.status,
    this.onTap,
  });
  final String title;
  final String subtitle;
  final String status;
  final VoidCallback? onTap; // null = no chevron

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(title),
    subtitle: Text(subtitle),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(status, style: Theme.of(context).textTheme.labelLarge),
        if (onTap != null) const Icon(Icons.chevron_right),
      ],
    ),
    onTap: onTap,
  );
}

/// Search bar + single-select filter chips + filtered list. Used by the "All …" list screens.
class FilteredList<T> extends StatefulWidget {
  const FilteredList({
    super.key,
    required this.hint,
    required this.filters,
    required this.items,
    required this.matches,
    required this.itemBuilder,
    this.scrollChips = false,
  });
  final String? hint; // null = no search bar
  final bool
  scrollChips; // true = one horizontally scrollable row instead of wrapping
  final List<String> filters; // first one is "All"
  final List<T> items;
  final bool Function(T item, String filter, String query) matches;
  final Widget Function(BuildContext, T) itemBuilder;

  @override
  State<FilteredList<T>> createState() => _FilteredListState<T>();
}

class _FilteredListState<T> extends State<FilteredList<T>> {
  static const _page = 12;

  late String _filter = widget.filters.first;
  String _query = '';
  final _scroll = ScrollController();
  int _visible = _page;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_more);
    WidgetsBinding.instance.addPostFrameCallback((_) => _more());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  Timer? _timer;

  void _more() {
    if (_timer != null || !mounted || !_scroll.hasClients) return;
    if (_visible >= _total || _scroll.position.extentAfter >= 50) return;
    _timer = Timer(const Duration(milliseconds: 400), () {
      _timer = null;
      if (mounted) setState(() => _visible += _page);
    });
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    _visible = _page;
  }

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final f in widget.filters)
        FilterChip(
          label: Text(f),
          selected: _filter == f,
          onSelected: (_) => setState(() {
            _filter = f;
            _reset();
          }),
        ),
    ];
    final shown = widget.items
        .where((i) => widget.matches(i, _filter, _query.toLowerCase()))
        .toList();
    _total = shown.length;
    WidgetsBinding.instance.addPostFrameCallback((_) => _more());
    return Column(
      children: [
        if (widget.hint != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SearchBar(
              hintText: widget.hint,
              elevation: const WidgetStatePropertyAll(0),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 20),
              ),
              trailing: const [Icon(Icons.search)],
              onChanged: (q) => setState(() {
                _query = q;
                _reset();
              }),
            ),
          ),
        if (widget.scrollChips)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(spacing: 8, children: chips),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Wrap(spacing: 8, runSpacing: 8, children: chips),
          ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            itemCount: (_visible < shown.length ? _visible : shown.length) +
                (_visible < shown.length ? 1 : 0),
            itemBuilder: (context, i) => i < _visible
                ? widget.itemBuilder(context, shown[i])
                : const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Grey circle avatar with name and email underneath (User detail, Profile).
class AvatarHeader extends StatelessWidget {
  const AvatarHeader(this.name, this.email, {super.key});
  final String name;
  final String email;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        CircleAvatar(
          radius: 44,
          backgroundColor: theme.colorScheme.primaryContainer,
          child: Text(
            name.isEmpty ? '?' : name[0].toUpperCase(),
            style: theme.textTheme.headlineLarge?.copyWith(
              color: theme.colorScheme.onPrimaryContainer,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text(name, style: theme.textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          email,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// OpenStreetMap view with a pin per venue (flutter_map).
/// With [onTap], tapping the map reports the tapped coordinates.
class VenueMap extends StatelessWidget {
  const VenueMap({
    super.key,
    required this.label,
    required this.pins,
    this.height = 260,
    this.onTap,
  });
  final String label;
  final List<LatLng> pins;
  final double height;
  final ValueChanged<LatLng>? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Card.filled(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: SizedBox(
            height: height,
            child: FlutterMap(
              options: MapOptions(
                // One pin (form) → centre on it; several (list) → fit them all.
                initialCenter: pins.length == 1 ? pins.first : campusCentre,
                initialZoom: 17,
                initialCameraFit: pins.length > 1
                    ? CameraFit.coordinates(
                        coordinates: pins,
                        padding: const EdgeInsets.all(40),
                        maxZoom: 18,
                      )
                    : null,
                onTap: onTap == null ? null : (_, point) => onTap!(point),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  // OSM tile policy: identify the app.
                  userAgentPackageName: 'com.campuscare.app.campus_care_app',
                ),
                MarkerLayer(
                  markers: [
                    for (final p in pins)
                      Marker(
                        point: p,
                        width: 36,
                        height: 36,
                        alignment: Alignment.topCenter, // pin tip on the spot
                        child: Icon(
                          Icons.location_on,
                          size: 36,
                          color: scheme.primary,
                        ),
                      ),
                  ],
                ),
                const SimpleAttributionWidget(
                  source: Text('OpenStreetMap contributors'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: Theme.of(
            context,
          ).textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// One-row app bar for the top-level tabs, with a large headline title.
AppBar tabAppBar(BuildContext context, String title, {List<Widget>? actions}) =>
    AppBar(
      title: Text(title, style: Theme.of(context).textTheme.headlineMedium),
      actions: actions,
    );

/// Default map centre (TAR UMT KL campus) for a new venue.
const campusCentre = LatLng(3.2155, 101.7265);
