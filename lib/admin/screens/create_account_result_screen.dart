import 'dart:async';

import 'package:flutter/material.dart';

import '../../shared/widgets/widgets.dart';

enum _Phase { loading, success, failed }

/// Loading → success / failed result of bulk account creation.
class CreateAccountResultScreen extends StatefulWidget {
  const CreateAccountResultScreen({
    super.key,
    this.total = 22,
    this.simulateFailure = false,
  });
  final int total;
  final bool simulateFailure; // demo switch until there is a real backend call

  @override
  State<CreateAccountResultScreen> createState() =>
      _CreateAccountResultScreenState();
}

class _CreateAccountResultScreenState extends State<CreateAccountResultScreen> {
  var _phase = _Phase.loading;
  var _done = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  // ponytail: fake progress ticker, replace with the real create-accounts call
  void _start() {
    setState(() {
      _phase = _Phase.loading;
      _done = 0;
    });
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (t) {
      setState(() => _done++);
      if (widget.simulateFailure && _done == 14) {
        t.cancel();
        setState(() => _phase = _Phase.failed);
      } else if (_done >= widget.total) {
        t.cancel();
        setState(() => _phase = _Phase.success);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (title, icon, headline, body, Widget? bar) = switch (_phase) {
      _Phase.loading => (
        'Creating accounts',
        const CircularProgressIndicator(),
        'Creating accounts…',
        '$_done of ${widget.total} done. Keep the app open.',
        null,
      ),
      _Phase.success => (
        'Done',
        const Icon(Icons.check, size: 36),
        '${widget.total} accounts created',
        'Login details were emailed to each new user.\n2 rows were skipped.',
        BottomActions(
          primary: 'Back to user list',
          onPrimary: () => Navigator.popUntil(context, (r) => r.isFirst),
        ),
      ),
      _Phase.failed => (
        'Something went wrong',
        const Icon(Icons.close, size: 36),
        'Couldn’t create accounts',
        'Network error. No accounts were created — you can try again safely.',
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
