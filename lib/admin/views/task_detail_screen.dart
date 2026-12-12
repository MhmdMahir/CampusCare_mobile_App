import 'package:flutter/material.dart';

import '../models/task.dart';
import '../view_models/completion_photos_view_model.dart';
import '../widgets/widgets.dart';

class TaskDetailScreen extends StatelessWidget {
  const TaskDetailScreen({
    super.key,
    required this.task,
    this.title = 'Task detail',
    this.bottomBar,
  });
  final Task task;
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
          Text(task.heading, style: text.titleLarge),
          const SizedBox(height: 12),
          DetailRow('Status', task.status.label),
          DetailRow('Report', task.reportTitle ?? '-'),
          DetailRow('Venue', task.location ?? '-'),
          DetailRow('Assigned to', task.assigneeLabel),
          DetailRow('Priority', task.priority.label),
          DetailRow('Due date', longDate(task.dueDate)),
          if (task.submittedAt != null)
            DetailRow('Completion submitted', dateTime(task.submittedAt!)),
          if (task.rejectReason != null)
            DetailRow('Sent back because', task.rejectReason!),
          if (task.description != null) ...[
            const SizedBox(height: 12),
            const SectionTitle('Instructions'),
            const SizedBox(height: 12),
            Text(task.description!, style: text.bodyMedium),
          ],
          const SizedBox(height: 12),
          const SectionTitle('Completion proof'),
          const SizedBox(height: 12),
          if (task.completionNote == null)
            Text('Not submitted yet.', style: text.bodyMedium)
          else ...[
            _CompletionPhotos(task.completionPhoto),
            const SizedBox(height: 12),
            Text(task.completionNote!, style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}

class _CompletionPhotos extends StatelessWidget {
  const _CompletionPhotos(this.raw);
  final String? raw;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: CompletionPhotosViewModel().urls(raw),
      builder: (context, snap) {
        final urls = snap.data;
        if (urls == null || urls.isEmpty) {
          return const PhotoPlaceholder(label: 'Completion photo', height: 150);
        }
        return Column(
          children: [
            for (final u in urls)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.network(
                    u,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
