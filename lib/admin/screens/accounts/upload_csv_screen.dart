import 'package:flutter/material.dart';

import '../../view_models/upload_csv_view_model.dart';
import 'csv_preview_screen.dart';
import '../../widgets/widgets.dart';

class UploadCsvScreen extends StatefulWidget {
  const UploadCsvScreen({super.key});

  @override
  State<UploadCsvScreen> createState() => _UploadCsvScreenState();
}

class _UploadCsvScreenState extends State<UploadCsvScreen> {
  final _model = UploadCsvViewModel();

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    await _model.pick();
    final message = _model.error;
    if (!mounted || message == null) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => _body(context, theme, scheme),
    );
  }

  Widget _body(BuildContext context, ThemeData theme, ColorScheme scheme) {
    final rows = _model.rows;
    final fileName = _model.fileName;
    return Scaffold(
      appBar: AppBar(title: const Text('Upload CSV')),
      bottomNavigationBar: BottomActions(
        primary: 'Next',
        onPrimary: rows.isEmpty
            ? null
            : () => push(context, CsvPreviewScreen(rows: rows)),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          Card.outlined(
            margin: EdgeInsets.zero,
            child: InkWell(
              onTap: _pick,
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
          if (fileName != null) ...[
            const SectionTitle('Selected file'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(fileName),
              subtitle: Text('${rows.length} rows'),
              trailing: const Text('Ready'),
            ),
          ],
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
