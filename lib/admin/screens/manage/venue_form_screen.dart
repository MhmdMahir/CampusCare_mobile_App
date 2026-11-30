import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../repositories/repositories.dart';

import '../../../shared/models/model_utils.dart';
import '../../../shared/models/venue.dart';
import '../../widgets/widgets.dart';

/// Add a venue, or edit [venue] when given.
class VenueFormScreen extends StatefulWidget {
  const VenueFormScreen({super.key, this.venue});
  final Venue? venue;

  @override
  State<VenueFormScreen> createState() => _VenueFormScreenState();
}

class _VenueFormScreenState extends State<VenueFormScreen> {
  late final _building = TextEditingController(text: widget.venue?.building);
  late final _floor = TextEditingController(text: widget.venue?.floor);
  late final _roomCode = TextEditingController(text: widget.venue?.roomCode);
  late var _lat = widget.venue?.latitude ?? campusCentre.latitude;
  late var _lng = widget.venue?.longitude ?? campusCentre.longitude;
  bool _showErrors = false;

  @override
  void dispose() {
    _building.dispose();
    _floor.dispose();
    _roomCode.dispose();
    super.dispose();
  }

  String? _blankToNull(TextEditingController c) =>
      c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final building = _building.text.trim();
    if (building.isEmpty) return setState(() => _showErrors = true);
    final save = widget.venue == null
        ? Repos.venues.insert
        : Repos.venues.update;
    await save(
      Venue(
        id: widget.venue?.id ?? newId(),
        building: building,
        floor: _blankToNull(_floor),
        roomCode: _blankToNull(_roomCode),
        latitude: _lat,
        longitude: _lng,
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final preview = Venue(
      id: '',
      building: '',
      latitude: _lat,
      longitude: _lng,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.venue == null ? 'Add venue' : 'Edit venue'),
      ),
      bottomNavigationBar: BottomActions(
        primary: 'Save venue',
        onPrimary: _save,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _building,
            decoration: InputDecoration(
              labelText: 'Building',
              hintText: 'e.g. Block D',
              errorText: _showErrors && _building.text.trim().isEmpty
                  ? 'Enter a building'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _floor,
            decoration: const InputDecoration(
              labelText: 'Floor',
              hintText: 'e.g. 2',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _roomCode,
            decoration: const InputDecoration(
              labelText: 'Room code',
              hintText: 'e.g. D201',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Location'),
          const SizedBox(height: 12),
          VenueMap(
            label: 'Tap the map to drop a pin',
            pins: [LatLng(_lat, _lng)],
            onTap: (p) {
              double r(double v) => (v * 10000).round() / 10000; // ~11 m
              setState(() {
                _lat = r(p.latitude);
                _lng = r(p.longitude);
              });
            },
          ),
          const SizedBox(height: 12),
          Text(
            preview.coordinates,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
