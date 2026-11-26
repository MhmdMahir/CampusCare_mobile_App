import 'package:flutter/material.dart';

import '../../../shared/models/app_user.dart';
import '../../../shared/repositories/repositories.dart';
import '../../../shared/widgets/widgets.dart';

enum _Phase { loading, success, failed }

class CsvImportResultScreen extends StatefulWidget {
  const CsvImportResultScreen({super.key, required this.users});

  final List<AppUser> users;

  @override
  State<CsvImportResultScreen> createState() => _CsvImportResultScreenState();
}

class _CsvImportResultScreenState extends State<CsvImportResultScreen> {
  var _phase = _Phase.loading;
  ImportResult? _result;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    setState(() => _phase = _Phase.loading);
    try {
      final result = await Repos.users.insertAll(widget.users);
      if (!mounted) return;
      setState(() {
        _result = result;
        _phase = _Phase.success;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _phase = _Phase.failed;
      });
    }
  }

  String get _successBody {
    final skipped = _result!.skipped;
    return [
      'Password: first name + last 5 digits of the ID.',
      if (skipped.isNotEmpty)
        'Skipped ${skipped.length}: ${skipped.join(', ')}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final (title, icon, headline, body, Widget? bar) = switch (_phase) {
      _Phase.loading => (
        'Creating accounts',
        const CircularProgressIndicator(),
        'Creating accounts…',
        'Creating ${widget.users.length} accounts. Keep the app open.',
        null,
      ),
      _Phase.success => (
        'Done',
        const Icon(Icons.check, size: 36),
        '${_result!.created} accounts created',
        _successBody,
        BottomActions(
          primary: 'Back to user list',
          onPrimary: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
      ),
      _Phase.failed => (
        'Something went wrong',
        const Icon(Icons.close, size: 36),
        'Couldn’t create accounts',
        '$_error. No accounts were created — you can try again safely.',
        BottomActions(
          secondary: 'Back',
          onSecondary: () => Navigator.pop(context),
          primary: 'Try again',
          onPrimary: _start,
        ),
      ),
    };
    final theme = Theme.of(context);
    return PopScope(
      canPop: _phase != _Phase.loading,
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
