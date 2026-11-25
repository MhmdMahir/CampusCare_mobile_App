import 'package:flutter/material.dart';

import 'pending_report_detail_screen.dart';
import 'widgets.dart';

/// List of reports waiting for review. Shown inside the Review tab.
class PendingReportsScreen extends StatelessWidget {
  const PendingReportsScreen({super.key});

  // Sample data from the Figma design. Replace with real data later.
  static const reports = [
    ('Broken ceiling fan', 'Block D · D201 · Electrical'),
    ('Wi-Fi keeps dropping', 'Cafeteria · Network'),
    ('Aircon dripping water', 'Block B · B210 · Air-cond'),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      for (final (title, subtitle) in reports)
        StatusTile(
          title: title,
          subtitle: subtitle,
          status: 'Pending',
          onTap: () => push(context, const PendingReportDetailScreen()),
        ),
    ],
  );
}
