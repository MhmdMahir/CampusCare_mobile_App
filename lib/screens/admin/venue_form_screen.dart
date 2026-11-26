import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'widgets.dart';

class VenueFormScreen extends StatefulWidget {
  const VenueFormScreen({super.key});

  @override
  State<VenueFormScreen> createState() => _VenueFormScreenState();
}

class _VenueFormScreenState extends State<VenueFormScreen> {
  Offset _pin = const Offset(170, 90);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Add venue')),
      bottomNavigationBar: BottomActions(
        primary: 'Save venue',
        onPrimary: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        children: [
          const TextField(
            decoration: InputDecoration(
              labelText: 'Venue name',
              hintText: 'e.g. Block D',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 18),
          const TextField(
            decoration: InputDecoration(
              labelText: 'Description',
              hintText: 'Floors, rooms, landmarks',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Location'),
          const SizedBox(height: 12),
          MapMock(
            label: 'Tap the map to drop a pin',
            height: 250,
            pins: [_pin],
            // centre the 28px pin on the tap point
            onTap: (p) => setState(() => _pin = p - const Offset(14, 28)),
          ),
          const SizedBox(height: 12),
          // ponytail: fixed sample coordinates; derive from the pin once a real map is used
          Text(
            sampleVenueCoordinates,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
