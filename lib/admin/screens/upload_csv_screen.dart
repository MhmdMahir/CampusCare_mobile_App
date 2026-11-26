import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'confirmation_list_screen.dart';
import '../../shared/widgets/widgets.dart';

class UploadCsvScreen extends StatelessWidget {
  const UploadCsvScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Upload CSV')),
      bottomNavigationBar: BottomActions(
        primary: 'Next',
        onPrimary: () => push(context, const ConfirmationListScreen()),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          // ponytail: no file picker package; tap is a no-op until one is added
          Card.outlined(
            margin: EdgeInsets.zero,
            child: InkWell(
              onTap: () {},
              child: SizedBox(
                height: 160,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 6,
                  children: [
                    Icon(Icons.upload_outlined, color: scheme.outline),
                    Text(
                      'Tap to choose a .csv file',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const SectionTitle('Selected file'),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(selectedCsvFile.name),
            subtitle: Text(selectedCsvFile.info),
            trailing: const Text('Ready'),
          ),
          Text(
            'We’ll check every row before anything is created.',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
