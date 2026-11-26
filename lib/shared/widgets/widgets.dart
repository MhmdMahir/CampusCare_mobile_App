import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../services/sqlite_service.dart';

/// Shared bits reused across admin screens.

void push(BuildContext context, Widget page) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => page));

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
  final _changes = SqliteService.instance.changes;
  late Future<T> _future = widget.load();

  void _reload() => _refresh();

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
          ? RefreshIndicator(onRefresh: _refresh, child: child)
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

/// Footer buttons pinned to the bottom of a screen. Pass as Scaffold.bottomNavigationBar.
/// With [secondary] null, only the full-width filled button is shown.
class BottomActions extends StatelessWidget {
  const BottomActions({
    super.key,
    required this.primary,
    required this.onPrimary,
    this.secondary,
    this.onSecondary,
  });
  final String primary;
  final VoidCallback onPrimary;
  final String? secondary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    const size = Size.fromHeight(40);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Row(
          spacing: 12,
          children: [
            if (secondary != null)
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: size),
                  onPressed: onSecondary,
                  child: Text(secondary!),
                ),
              ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: size),
                onPressed: onPrimary,
                child: Text(primary),
              ),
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
  late String _filter = widget.filters.first;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final chips = [
      for (final f in widget.filters)
        FilterChip(
          label: Text(f),
          selected: _filter == f,
          onSelected: (_) => setState(() => _filter = f),
        ),
    ];
    final shown = widget.items
        .where((i) => widget.matches(i, _filter, _query.toLowerCase()))
        .toList();
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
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
              onChanged: (q) => setState(() => _query = q),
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
        for (final item in shown) widget.itemBuilder(context, item),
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
          backgroundColor: theme.colorScheme.surfaceContainerHighest,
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

/// Mock map from the design: grey block with two roads each way and pin icons.
/// [pins] are offsets in a 328-wide box. Tapping reports the tapped position.
// ponytail: drawn mock, swap for flutter_map (already in pubspec) when venues get real coordinates
class MapMock extends StatelessWidget {
  const MapMock({
    super.key,
    required this.label,
    required this.pins,
    this.height = 260,
    this.onTap,
  });
  final String label;
  final List<Offset> pins;
  final double height;
  final ValueChanged<Offset>? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final road = scheme.outlineVariant;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: scheme.surfaceContainerHighest,
      clipBehavior: Clip.antiAlias,
      child: GestureDetector(
        onTapUp: onTap == null ? null : (d) => onTap!(d.localPosition),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Stack(
            children: [
              for (final top in [70.0, 170.0])
                Positioned(
                  top: top,
                  left: 0,
                  right: 0,
                  height: 10,
                  child: ColoredBox(color: road),
                ),
              for (final left in [120.0, 260.0])
                Positioned(
                  left: left,
                  top: 0,
                  bottom: 0,
                  width: 10,
                  child: ColoredBox(color: road),
                ),
              for (final p in pins)
                Positioned(
                  left: p.dx,
                  top: p.dy,
                  child: Icon(
                    Icons.location_on_outlined,
                    size: 28,
                    color: scheme.onSurface,
                  ),
                ),
              Positioned(
                left: 12,
                bottom: 12,
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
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

/// Pinned one-row app bar for the top-level tabs, with a large headline title.
SliverAppBar tabAppBar(
  BuildContext context,
  String title, {
  List<Widget>? actions,
}) => SliverAppBar(
  pinned: true,
  title: Text(title, style: Theme.of(context).textTheme.headlineMedium),
  actions: actions,
);

// ---- Mock map <-> coordinates ----
// ponytail: linear mapping over a ~200 m box around campus; replace with flutter_map later

const mapMockHeight = 250.0;
const mapCentre = (lat: 3.2155, lng: 101.7265);
const _mapSpan = 0.002; // degrees across the mock map
const _mapWidth = 328.0;

/// Top-left offset for a 28px pin whose tip sits on (lat, lng).
Offset venuePinOffset(double lat, double lng) => Offset(
  _mapWidth / 2 + (lng - mapCentre.lng) / _mapSpan * _mapWidth - 14,
  mapMockHeight / 2 - (lat - mapCentre.lat) / _mapSpan * mapMockHeight - 28,
);

/// Coordinates for a tap on the mock map, rounded to 4 decimals.
({double lat, double lng}) venueLatLngAt(Offset tap) {
  double r(double v) => (v * 10000).round() / 10000;
  return (
    lat: r(
      mapCentre.lat + (mapMockHeight / 2 - tap.dy) / mapMockHeight * _mapSpan,
    ),
    lng: r(mapCentre.lng + (tap.dx - _mapWidth / 2) / _mapWidth * _mapSpan),
  );
}

/// Role-specific rows shared by User detail and Profile.
List<Widget> userDetailRows(AppUser u) => [
  DetailRow('Role', u.role.label),
  if (u.campusId != null)
    DetailRow(
      u.role == UserRole.student ? 'Student ID' : 'Staff ID',
      u.campusId!,
    ),
  if (u.faculty != null) DetailRow('Faculty', u.faculty!),
  if (u.department != null) DetailRow('Department', u.department!),
  if (u.joinedAt != null) DetailRow('Joined', longDate(u.joinedAt!)),
];
