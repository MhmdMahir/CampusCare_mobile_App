import 'package:flutter/material.dart';

import '../../../shared/models/app_user.dart';
import '../../view_models/csv_import_view_model.dart';
import '../../widgets/widgets.dart';

class CsvImportResultScreen extends StatefulWidget {
  const CsvImportResultScreen({super.key, required this.users});

  final List<AppUser> users;

  @override
  State<CsvImportResultScreen> createState() => _CsvImportResultScreenState();
}

class _CsvImportResultScreenState extends State<CsvImportResultScreen> {
  late final _model = CsvImportViewModel(widget.users);

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    final (title, icon, headline, body, Widget? bar) = switch (_model.phase) {
      ImportPhase.loading => (
        'Creating accounts',
        const CircularProgressIndicator(),
        'Creating accounts…',
        'Creating ${widget.users.length} accounts. Keep the app open.',
        null,
      ),
      ImportPhase.success => (
        'Done',
        const Icon(Icons.check, size: 36),
        '${_model.result!.created} accounts created',
        _model.successBody,
        BottomActions(
          primary: 'Back to user list',
          onPrimary: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
      ),
      ImportPhase.failed => (
        'Something went wrong',
        const Icon(Icons.close, size: 36),
        'Couldn’t create accounts',
        'Couldn’t reach the server. Try again — accounts that were already created are skipped.',
        BottomActions(
          onlineOnly: true,
          secondary: 'Back',
          onSecondary: () => Navigator.pop(context),
          primary: 'Try again',
          onPrimary: _model.start,
        ),
      ),
    };
    final theme = Theme.of(context);
    return PopScope(
      canPop: _model.phase != ImportPhase.loading,
      child: Scaffold(
        bottomNavigationBar: bar,
        body: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              title: Text(title, style: theme.textTheme.headlineMedium),
              automaticallyImplyLeading: false,
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor:
                          theme.colorScheme.surfaceContainerHighest,
                      foregroundColor: theme.colorScheme.onSurface,
                      child: icon,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      headline,
                      style: theme.textTheme.titleLarge,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      body,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
