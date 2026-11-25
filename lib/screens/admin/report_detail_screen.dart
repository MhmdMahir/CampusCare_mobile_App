import 'package:flutter/material.dart';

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
          Text('Broken ceiling fan', style: text.titleLarge),
          const SizedBox(height: 12),
          DetailRow('Status', status),
          const DetailRow('Report ID', 'R-0142'),
          const DetailRow('Category', 'Electrical'),
          const DetailRow('Venue', 'Block D · D201'),
          const DetailRow('Reported by', 'Lim Wei Jie'),
          const DetailRow('Submitted', '12 Nov 2026, 10:24'),
          const SizedBox(height: 12),
          const SectionTitle('Description'),
          const SizedBox(height: 12),
          Text(
            'The ceiling fan at the back of the room wobbles and makes a grinding noise when switched on.',
            style: text.bodyMedium,
          ),
        ],
      ),
    );
  }
}
