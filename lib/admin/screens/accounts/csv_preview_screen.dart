import 'package:flutter/material.dart';

import '../../../stub/sample_data.dart';

import 'csv_import_result_screen.dart';
import '../../../shared/widgets/widgets.dart';

/// Preview of parsed CSV rows before accounts are created.
class CsvPreviewScreen extends StatelessWidget {
  const CsvPreviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm accounts')),
      bottomNavigationBar: BottomActions(
        primary: 'Confirm & create ${csvCounts.valid} accounts',
        onPrimary: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CsvImportResultScreen()),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              '${csvCounts.valid} accounts will be created · ${csvCounts.errors} rows will be skipped',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: FilteredList(
              hint: null,
              filters: [
                'All (${csvCounts.total})',
                'Valid (${csvCounts.valid})',
                'Errors (${csvCounts.errors})',
              ],
              items: csvRows,
              matches: (r, filter, _) => switch (filter) {
                _ when filter.startsWith('Valid') => r.$3 != 'Error',
                _ when filter.startsWith('Errors') => r.$3 == 'Error',
                _ => true,
              },
              itemBuilder: (context, r) => StatusTile(
                title: r.$1,
                subtitle: r.$4.isEmpty ? r.$2 : '${r.$2} · ${r.$4}',
                status: r.$3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
