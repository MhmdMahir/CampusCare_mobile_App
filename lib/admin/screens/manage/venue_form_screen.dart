import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../../shared/repositories/repositories.dart';

import '../../../shared/models/venue.dart';
import '../../../shared/widgets/widgets.dart';

/// Add a venue, or edit [venue] when given.
class VenueFormScreen extends StatefulWidget {
  const VenueFormScreen({super.key, this.venue});
  final Venue? venue;

  @override
  State<VenueFormScreen> createState() => _VenueFormScreenState();
}

class _VenueFormScreenState extends State<VenueFormScreen> {
  late final _name = TextEditingController(text: widget.venue?.name);
  late final _description = TextEditingController(
    text: widget.venue?.description,
  );
  late var _lat = widget.venue?.latitude ?? campusCentre.latitude;
  late var _lng = widget.venue?.longitude ?? campusCentre.longitude;
  bool _showErrors = false;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _showErrors = true);
    final save = widget.venue == null
        ? Repos.venues.insert
        : Repos.venues.update;
    await save(
      Venue(
        id: widget.venue?.id,
        name: name,
        description: _description.text.trim(),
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
      name: '',
      description: '',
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
            controller: _name,
            decoration: InputDecoration(
              labelText: 'Venue name',
              hintText: 'e.g. Block D',
              errorText: _showErrors && _name.text.trim().isEmpty
                  ? 'Enter a name'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _description,
            decoration: const InputDecoration(
              labelText: 'Description',
              hintText: 'Floors, rooms, landmarks',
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
