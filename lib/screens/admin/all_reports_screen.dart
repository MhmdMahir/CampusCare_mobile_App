import 'package:flutter/material.dart';

import 'report_detail_screen.dart';
import 'widgets.dart';

class AllReportsScreen extends StatelessWidget {
  const AllReportsScreen({super.key});

  // Sample data from the Figma design. Replace with real data later.
  static const _reports = [
    ('Broken ceiling fan', 'Block D · D201 · Electrical', 'Pending'),
    ('Leaking pipe in washroom', 'Library · Level 2 · Plumbing', 'Approved'),
    ('Projector not working', 'Block K · K305 · Electrical', 'Rejected'),
    ('Wobbly chair', 'Block A · A102 · Furniture', 'Approved'),
    ('Wi-Fi keeps dropping', 'Cafeteria · Network', 'Pending'),
    ('Aircon dripping water', 'Block B · B210 · Air-cond', 'Pending'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All reports')),
      body: FilteredList(
        hint: 'Search reports',
        filters: const ['All', 'Pending', 'Approved', 'Rejected'],
        items: _reports,
        matches: (r, filter, q) =>
            (filter == 'All' || r.$3 == filter) &&
            '${r.$1} ${r.$2}'.toLowerCase().contains(q),
        itemBuilder: (context, r) => StatusTile(
          title: r.$1,
          subtitle: r.$2,
          status: r.$3,
          onTap: () => push(context, const ReportDetailScreen()),
        ),
      ),
    );
  }
}
