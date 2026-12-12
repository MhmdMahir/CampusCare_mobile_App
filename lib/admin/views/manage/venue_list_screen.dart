import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../../view_models/manage_list_view_model.dart';
import 'venue_form_screen.dart';
import '../../widgets/widgets.dart';

class VenueListScreen extends StatelessWidget {
  const VenueListScreen({super.key});

  @override
  Widget build(BuildContext context) => DbBuilder(
    pullToRefresh: true,
    load: const ManageListViewModel().venues,
    builder: (context, venues) => ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: VenueMap(
            label: 'Tap a venue below to edit it',
            pins: [
              for (final v in venues)
                if (v.latitude != null && v.longitude != null)
                  LatLng(v.latitude!, v.longitude!),
            ],
          ),
        ),
        const SizedBox(height: 12),
        for (final v in venues)
          ListTile(
            title: Text(v.label),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => push(context, VenueFormScreen(venue: v)),
            onLongPress: () async {
              final ok = await confirmDelete(
                context,
                v.label,
                'Existing reports keep this venue, but new reports can’t select it. This can’t be undone.',
              );
              if (!ok) return;
              try {
                await const ManageListViewModel().deleteVenue(v.id);
                if (context.mounted) showMessage(context, 'Venue deleted');
              } catch (_) {
                if (context.mounted) {
                  showMessage(context, 'Couldn’t delete. Try again.');
                }
              }
            },
          ),
      ],
    ),
  );
}
