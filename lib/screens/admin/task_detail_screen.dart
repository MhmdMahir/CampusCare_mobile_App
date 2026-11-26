import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'widgets.dart';

/// Task detail. View-only from Dashboard; the Review flow passes a title,
/// status and [bottomBar] with Reject / Approve.
class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({
    super.key,
    this.title = 'Task detail',
    this.status = 'Completed',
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
          Text(sampleTask.title, style: text.titleLarge),
          const SizedBox(height: 12),
          DetailRow('Status', status),
          for (final (label, value) in sampleTask.fields)
            DetailRow(label, value),
          const SizedBox(height: 12),
          const SectionTitle('Completion proof'),
          const SizedBox(height: 12),
          const PhotoPlaceholder(label: 'Completion photo', height: 150),
          const SizedBox(height: 12),
          Text(sampleTask.proof, style: text.bodyMedium),
        ],
      ),
    );
  }
}
