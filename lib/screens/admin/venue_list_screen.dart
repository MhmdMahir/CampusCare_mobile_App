import 'package:flutter/material.dart';

import 'venue_form_screen.dart';
import 'widgets.dart';

/// Venue map + list shown inside the Manage tab. Tap edits, long-press deletes.
class VenueListScreen extends StatefulWidget {
  const VenueListScreen({super.key});

  @override
  State<VenueListScreen> createState() => _VenueListScreenState();
}

class _VenueListScreenState extends State<VenueListScreen> {
  // Sample data from the Figma design. Replace with real data later.
  final _venues = [
    ('Block A', 'Floors 1–4 · 32 rooms'),
    ('Block D', 'Floors 1–3 · 24 rooms'),
    ('Library', 'Levels 1–4'),
    ('Cafeteria', 'Ground floor'),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(bottom: 88), // clear the FAB
    children: [
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 16),
        child: MapMock(
          label: 'Map view',
          pins: [
            Offset(60, 40),
            Offset(190, 110),
            Offset(300, 60),
            Offset(90, 190),
          ],
        ),
      ),
      const SizedBox(height: 12),
      for (final v in _venues)
        ListTile(
          title: Text(v.$1),
          subtitle: Text(v.$2),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => push(context, const VenueFormScreen()),
          onLongPress: () async {
            final ok = await confirmDelete(
              context,
              v.$1,
              'Existing reports keep this venue, but new reports can’t select it. This can’t be undone.',
            );
            if (ok) setState(() => _venues.remove(v));
          },
        ),
    ],
  );
}
