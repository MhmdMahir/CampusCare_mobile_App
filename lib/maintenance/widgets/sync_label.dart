import 'package:flutter/material.dart';

import '../models/maintenance_task.dart';

class SyncLabel extends StatelessWidget {
  const SyncLabel({super.key, required this.task});

  final MaintenanceTask task;

  @override
  Widget build(BuildContext context) {
    final label = task.syncLabel;
    if (label == null) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          task.syncState == TaskSyncState.failed
              ? Icons.error_outline
              : Icons.cloud_upload_outlined,
          size: 14,
          color: task.syncState == TaskSyncState.failed
              ? scheme.error
              : scheme.tertiary,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: task.syncState == TaskSyncState.failed
                    ? scheme.error
                    : scheme.tertiary,
              ),
        ),
      ],
    );
  }
}
