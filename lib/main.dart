import 'package:flutter/material.dart';

import 'campus_reports.dart';
import 'reporter_home.dart';
import 'reporter_repository.dart';
import 'tarumt_campus.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CampusCare',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: campusBlue),
      fontFamily: 'Inter',
      scaffoldBackgroundColor: Colors.white,
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
    ),
    home: const _CampusStartup(),
  );
}

class _CampusStartup extends StatefulWidget {
  const _CampusStartup();

  @override
  State<_CampusStartup> createState() => _CampusStartupState();
}

class _CampusStartupState extends State<_CampusStartup> {
  late Future<({TarumtCampus campus, ReporterRepository repository})> _startup =
      _load();

  Future<({TarumtCampus campus, ReporterRepository repository})> _load() async {
    final campus = await TarumtCampus.load();
    const project = String.fromEnvironment('SUPABASE_URL');
    const key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');
    final repository = project.isEmpty && key.isEmpty
        ? DemoReporterRepository(campus)
        : SharedReporterRepository(project, key);
    return (campus: campus, repository: repository);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _startup,
    builder: (context, snapshot) {
      if (snapshot.data case final data?) {
        return ReporterApp(campus: data.campus, repository: data.repository);
      }
      return Scaffold(
        body: Center(
          child: snapshot.hasError
              ? Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(switch (snapshot.error) {
                        ReporterException(:final message) => message,
                        _ => 'Could not load the TAR UMT campus map.',
                      }),
                      TextButton(
                        onPressed: () => setState(() => _startup = _load()),
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              : const CircularProgressIndicator(),
        ),
      );
    },
  );
}

class ReporterApp extends StatefulWidget {
  const ReporterApp({
    super.key,
    required this.campus,
    required this.repository,
  });

  final TarumtCampus campus;
  final ReporterRepository repository;

  @override
  State<ReporterApp> createState() => _ReporterAppState();
}

class _ReporterAppState extends State<ReporterApp> {
  Reporter? _reporter;

  @override
  Widget build(BuildContext context) {
    if (_reporter case final reporter?) {
      return ReporterHome(
        key: ValueKey(reporter.id),
        campus: widget.campus,
        repository: widget.repository,
        reporter: reporter,
        onSignOut: () {
          widget.repository.signOut();
          setState(() => _reporter = null);
        },
      );
    }
    return _ReporterSignIn(
      repository: widget.repository,
      onSignIn: (reporter) => setState(() => _reporter = reporter),
    );
  }
}

class _ReporterSignIn extends StatefulWidget {
  const _ReporterSignIn({required this.repository, required this.onSignIn});
  final ReporterRepository repository;
  final ValueChanged<Reporter> onSignIn;

  @override
  State<_ReporterSignIn> createState() => _ReporterSignInState();
}

class _ReporterSignInState extends State<_ReporterSignIn> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _loading = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn([ReporterRole role = ReporterRole.student]) async {
    if (!widget.repository.isDemo &&
        (_email.text.trim().isEmpty || _password.text.isEmpty)) {
      setState(() => _error = 'Enter your campus email and password.');
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final reporter = await widget.repository.signIn(
        email: _email.text.trim(),
        password: _password.text,
        demoRole: role,
      );
      if (mounted) widget.onSignIn(reporter);
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error is ReporterException
              ? error.message
              : 'Could not connect. Check your connection and try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = widget.repository.isDemo;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: AutofillGroup(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.location_city_outlined,
                      color: campusBlue,
                      size: 48,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'CampusCare',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    const Text('Facility reporting for TAR UMT Kuala Lumpur'),
                    const SizedBox(height: 24),
                    if (demo) ...[
                      const Text(
                        'Demo mode. Reports are saved on this device.',
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: _loading
                            ? null
                            : () => _signIn(ReporterRole.student),
                        child: const Text('Continue as demo student'),
                      ),
                      OutlinedButton(
                        onPressed: _loading
                            ? null
                            : () => _signIn(ReporterRole.staff),
                        child: const Text('Continue as demo staff'),
                      ),
                    ] else ...[
                      TextField(
                        enabled: !_loading,
                        controller: _email,
                        autofillHints: const [AutofillHints.username],
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Campus email',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        enabled: !_loading,
                        controller: _password,
                        autofillHints: const [AutofillHints.password],
                        obscureText: true,
                        onSubmitted: (_) => _signIn(),
                        decoration: const InputDecoration(
                          labelText: 'Password',
                        ),
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: _loading ? null : _signIn,
                        child: Text(_loading ? 'Signing in…' : 'Sign in'),
                      ),
                    ],
                    if (_error case final error?)
                      Text(
                        error,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
