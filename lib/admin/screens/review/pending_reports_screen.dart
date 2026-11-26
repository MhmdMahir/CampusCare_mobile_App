import 'package:flutter/material.dart';

import '../../../shared/models/report.dart';
import 'pending_report_detail_screen.dart';
import '../../../shared/widgets/widgets.dart';

/// List of reports waiting for review. Shown inside the Review tab.
class PendingReportsScreen extends StatelessWidget {
  const PendingReportsScreen({super.key, required this.reports});
  final List<Report> reports;

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.zero,
      children: [
        if (reports.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: Text('No reports waiting for review.')),
          ),
        for (final r in reports)
          StatusTile(
            title: r.title,
            subtitle: r.subtitle,
            status: r.status.label,
            onTap: () => push(context, PendingReportDetailScreen(report: r)),
          ),
      ],
    );
  }
}
