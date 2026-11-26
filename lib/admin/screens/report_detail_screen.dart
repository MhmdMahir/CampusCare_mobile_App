import 'package:flutter/material.dart';

import '../../shared/models/report.dart';
import '../../shared/widgets/widgets.dart';

/// Report detail. View-only from Dashboard; the Review flow passes a title
/// and [bottomBar] with Reject / Approve.
class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({
    super.key,
    required this.report,
    this.title = 'Report detail',
    this.bottomBar,
  });
  final Report report;
  final String title;
  final Widget? bottomBar;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      bottomNavigationBar: bottomBar,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          const PhotoPlaceholder(label: 'Report photo'),
          const SizedBox(height: 12),
          Text(report.title, style: text.titleLarge),
          const SizedBox(height: 12),
          DetailRow('Status', report.status.label),
          DetailRow('Report ID', report.id),
          DetailRow('Category', report.category),
          DetailRow('Venue', report.location),
          DetailRow('Reported by', report.reportedBy),
          DetailRow('Submitted', dateTime(report.submittedAt)),
          if (report.rejectReason != null)
            DetailRow('Reject reason', report.rejectReason!),
          const SizedBox(height: 12),
          const SectionTitle('Description'),
          const SizedBox(height: 12),
          Text(report.description, style: text.bodyMedium),
        ],
      ),
    );
  }
}
