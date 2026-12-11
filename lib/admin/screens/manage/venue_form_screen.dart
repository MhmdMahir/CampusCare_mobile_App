import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import '../../../shared/models/venue.dart';
import '../../view_models/venue_form_view_model.dart';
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
  late final _model = VenueFormViewModel(widget.venue);

  @override
  void dispose() {
    _model.dispose();
    _building.dispose();
    _floor.dispose();
    _roomCode.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await _model.save(
      _building.text,
      _floor.text,
      _roomCode.text,
    );
    if (!saved || !mounted) return;
    Navigator.pop(context);
    messenger.showSnackBar(const SnackBar(content: Text('Venue saved')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.venue == null ? 'Add venue' : 'Edit venue'),
      ),
      bottomNavigationBar: BottomActions(
        onlineOnly: true,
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
              errorText: _model.showErrors && _building.text.trim().isEmpty
                  ? 'Enter a building'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _floor,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
              labelText: 'Floor',
              hintText: 'e.g. 2',
              errorText: _model.showErrors && _floor.text.trim().isEmpty
                  ? 'Enter a floor number'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _roomCode,
            decoration: InputDecoration(
              labelText: 'Room code',
              hintText: 'e.g. D201',
              errorText: _model.showErrors && _roomCode.text.trim().isEmpty
                  ? 'Enter a room code'
                  : null,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Location'),
          const SizedBox(height: 12),
          VenueMap(
            label: 'Tap the map to drop a pin',
            pins: [LatLng(_model.lat, _model.lng)],
            onTap: _model.dropPin,
          ),
          const SizedBox(height: 12),
          Text(
            _model.coordinates,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
