import 'package:flutter/material.dart';

import '../../shared/models/report.dart';
import 'pending_report_detail_screen.dart';
import 'widgets.dart';

/// List of reports waiting for review. Shown inside the Review tab.
class PendingReportsScreen extends StatelessWidget {
  const PendingReportsScreen({super.key, required this.reports});
  final List<Report> reports;

  @override
  Widget build(BuildContext context) {
    if (reports.isEmpty) {
      return const Center(child: Text('No reports waiting for review.'));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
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
