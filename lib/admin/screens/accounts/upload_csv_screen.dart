import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../services/account_service.dart';
import 'csv_preview_screen.dart';
import '../../../shared/widgets/widgets.dart';

class UploadCsvScreen extends StatefulWidget {
  const UploadCsvScreen({super.key});

  @override
  State<UploadCsvScreen> createState() => _UploadCsvScreenState();
}

class _UploadCsvScreenState extends State<UploadCsvScreen> {
  String? _fileName;
  List<CsvRow> _rows = const [];

  Future<void> _pick() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['csv'],
    );
    if (picked.isEmpty) return;
    final file = picked.first;
    String message;
    try {
      final rows = parseAccountsCsvBytes(await file.readAsBytes());
      if (!mounted) return;
      setState(() {
        _fileName = file.name;
        _rows = rows;
      });
      return;
    } on FormatException catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Couldn’t read that file';
    }
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Upload CSV')),
      bottomNavigationBar: BottomActions(
        primary: 'Next',
        onPrimary: _rows.isEmpty
            ? null
            : () => push(context, CsvPreviewScreen(rows: _rows)),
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
          if (_fileName != null) ...[
            const SectionTitle('Selected file'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(_fileName!),
              subtitle: Text('${_rows.length} rows'),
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
