import 'package:flutter/material.dart';

import '../../services/account_service.dart';
import 'csv_import_result_screen.dart';
import '../../widgets/widgets.dart';

class CsvPreviewScreen extends StatelessWidget {
  const CsvPreviewScreen({super.key, required this.rows});

  final List<CsvRow> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valid = [for (final r in rows) ?r.user];
    final errors = rows.length - valid.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm accounts')),
      bottomNavigationBar: BottomActions(
        onlineOnly: true,
        primary: 'Confirm & create ${valid.length} accounts',
        onPrimary: valid.isEmpty
            ? null
            : () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(
                  builder: (_) => CsvImportResultScreen(users: valid),
                ),
              ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              '${valid.length} accounts will be created · $errors rows will be skipped',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: FilteredList(
              hint: null,
              filters: [
                'All (${rows.length})',
                'Valid (${valid.length})',
                'Errors ($errors)',
              ],
              items: rows,
              matches: (r, filter, _) => switch (filter) {
                _ when filter.startsWith('Valid') => r.isValid,
                _ when filter.startsWith('Errors') => !r.isValid,
                _ => true,
              },
              itemBuilder: (context, r) => StatusTile(
                title: r.name.isEmpty ? '(missing name)' : r.name,
                subtitle: r.isValid
                    ? r.user!.email
                    : 'row ${r.line} · ${r.error}',
                status: r.user?.role.label ?? 'Error',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
