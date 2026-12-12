import 'package:flutter/material.dart';

import '../repositories/offline_reporter_repository.dart';
import '../services/reporter_repository.dart';
import '../view_models/reporter_session_view_model.dart';
import '../widgets/reporter_design.dart';
import 'reporter_home.dart';

class ReporterApp extends StatefulWidget {
  const ReporterApp({super.key, required this.repository});

  final ReporterRepository repository;

  @override
  State<ReporterApp> createState() => _ReporterAppState();
}

class _ReporterAppState extends State<ReporterApp> {
  late ReporterSessionViewModel _model = ReporterSessionViewModel(
    widget.repository,
  );

  @override
  void didUpdateWidget(covariant ReporterApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(widget.repository, oldWidget.repository)) {
      _model.dispose();
      _model = ReporterSessionViewModel(widget.repository);
    }
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) {
      final repository = widget.repository;
      if (_model.restoring) {
        return const Scaffold(
          body: Center(
            child: CircularProgressIndicator(
              semanticsLabel: 'Restoring session',
            ),
          ),
        );
      }
      if (_model.reporter case final reporter?) {
        final home = ReporterHome(
          key: ValueKey(reporter.id),
          repository: repository,
          reporter: reporter,
          onSignOut: _model.signOut,
        );
        if (repository is OfflineReporterRepository) {
          return _ReporterNavigator(key: ValueKey(reporter.id), home: home);
        }
        return home;
      }
      return _ReporterSignIn(repository: repository, model: _model);
    },
  );
}

class _ReporterNavigator extends StatefulWidget {
  const _ReporterNavigator({super.key, required this.home});
  final ReporterHome home;

  @override
  State<_ReporterNavigator> createState() => _ReporterNavigatorState();
}

class _ReporterNavigatorState extends State<_ReporterNavigator> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (result) => _navigator.currentState?.pop(result),
    child: Navigator(
      key: _navigator,
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => widget.home),
    ),
  );
}

class _ReporterSignIn extends StatefulWidget {
  const _ReporterSignIn({required this.repository, required this.model});
  final ReporterRepository repository;
  final ReporterSessionViewModel model;

  @override
  State<_ReporterSignIn> createState() => _ReporterSignInState();
}

class _ReporterSignInState extends State<_ReporterSignIn> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? get _error => widget.model.error;
  bool get _loading => widget.model.loading;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() => widget.model.signIn(_email.text, _password.text);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: reporterHeader(
        'Campus Facility Report',
        'Sign in with your campus account',
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 36, 16, 24),
              children: [
                Center(
                  child: Container(
                    width: 108,
                    height: 108,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: reporterTint,
                      borderRadius: BorderRadius.circular(29),
                    ),
                    child: const Text(
                      'C',
                      style: TextStyle(
                        fontSize: 62,
                        fontWeight: FontWeight.w600,
                        color: reporterPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'CampusCare',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Report issues. Improve campus.',
                  textAlign: TextAlign.center,
                  style: reporterCaption,
                ),
                const SizedBox(height: 50),
                AutofillGroup(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Campus email', style: reporterCaption),
                      const SizedBox(height: 7),
                      TextField(
                        enabled: !_loading,
                        controller: _email,
                        autofillHints: const [AutofillHints.username],
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          hintText: 'Enter your campus email',
                        ),
                      ),
                      const SizedBox(height: 15),
                      const Text('Password', style: reporterCaption),
                      const SizedBox(height: 7),
                      TextField(
                        enabled: !_loading,
                        controller: _password,
                        autofillHints: const [AutofillHints.password],
                        obscureText: true,
                        onSubmitted: (_) => _signIn(),
                        decoration: const InputDecoration(
                          hintText: 'Enter your password',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _loading ? null : _signIn,
                  child: Text(_loading ? 'Signing in…' : 'Sign in'),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: 10),
                  Text(
                    error,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                const Text(
                  'For TARUMT students and staff',
                  textAlign: TextAlign.center,
                  style: reporterCaption,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
