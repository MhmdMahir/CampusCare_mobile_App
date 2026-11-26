import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'pending_report_detail_screen.dart';
import 'widgets.dart';

/// List of reports waiting for review. Shown inside the Review tab.
class PendingReportsScreen extends StatelessWidget {
  const PendingReportsScreen({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    padding: EdgeInsets.zero,
    children: [
      for (final (title, subtitle) in pendingReports)
        StatusTile(
          title: title,
          subtitle: subtitle,
          status: 'Pending',
          onTap: () => push(context, const PendingReportDetailScreen()),
        ),
    ],
  );
}
