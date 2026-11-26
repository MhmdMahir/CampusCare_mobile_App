import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'widgets.dart';

/// Report detail. View-only from Dashboard; the Review flow passes a title,
/// status and [bottomBar] with Reject / Approve.
class ReportDetailScreen extends StatelessWidget {
  const ReportDetailScreen({
    super.key,
    this.title = 'Report detail',
    this.status = 'Approved',
    this.bottomBar,
  });
  final String title;
  final String status;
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
          Text(sampleReport.title, style: text.titleLarge),
          const SizedBox(height: 12),
          DetailRow('Status', status),
          for (final (label, value) in sampleReport.fields)
            DetailRow(label, value),
          const SizedBox(height: 12),
          const SectionTitle('Description'),
          const SizedBox(height: 12),
          Text(sampleReport.description, style: text.bodyMedium),
        ],
      ),
    );
  }
}
