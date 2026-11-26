import 'package:flutter/material.dart';

import 'upload_csv_screen.dart';
import '../../../shared/widgets/widgets.dart';

/// Bulk account creation: explains the CSV format.
class CreateAccountScreen extends StatelessWidget {
  const CreateAccountScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Create accounts')),
      bottomNavigationBar: BottomActions(
        primary: 'Upload CSV',
        onPrimary: () => push(context, const UploadCsvScreen()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Text(
            'Create accounts in bulk by uploading a CSV file.',
            style: text.bodyMedium,
          ),
          const SizedBox(height: 12),
          Card.filled(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text('CSV format', style: text.titleSmall),
                  Text('name, email, role, id', style: muted),
                  Text(
                    'role = student | staff | maintenance | admin',
                    style: muted,
                  ),
                  Text(
                    'One account per row, header row required',
                    style: muted,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(40),
            ),
            // ponytail: no file export yet; wire to share/save when backend exists
            onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Template download not available yet'),
              ),
            ),
            child: const Text('Download template'),
          ),
        ],
      ),
    );
  }
}
