import 'package:flutter/material.dart';

import 'campus_reports.dart';
import 'reporter_home.dart';
import 'reporter_design.dart';
import 'reporter_repository.dart';
import 'tarumt_campus.dart';

void main() => runApp(const MyApp());

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CampusCare',
    debugShowCheckedModeBanner: false,
    theme: reporterTheme(),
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

  void _forgotPassword(SharedReporterRepository repository) {
    Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _PasswordRecovery(
          repository: repository,
          initialEmail: _email.text.trim(),
        ),
      ),
    ).then((changed) {
      if (mounted && changed == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed. Sign in with your new password.'),
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final repository = widget.repository;
    final demo = repository.isDemo;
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
                if (demo) ...[
                  const Text(
                    'Demo mode · Reports are saved on this device.',
                    textAlign: TextAlign.center,
                    style: reporterCaption,
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _loading
                        ? null
                        : () => _signIn(ReporterRole.student),
                    child: const Text('Continue as demo student'),
                  ),
                  TextButton(
                    onPressed: _loading
                        ? null
                        : () => _signIn(ReporterRole.staff),
                    child: const Text('Continue as demo staff'),
                  ),
                ] else ...[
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
                  if (repository is SharedReporterRepository)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading
                            ? null
                            : () => _forgotPassword(repository),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _loading ? null : _signIn,
                    child: Text(_loading ? 'Signing in…' : 'Sign in'),
                  ),
                ],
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

class _PasswordRecovery extends StatefulWidget {
  const _PasswordRecovery({
    required this.repository,
    required this.initialEmail,
  });
  final SharedReporterRepository repository;
  final String initialEmail;

  @override
  State<_PasswordRecovery> createState() => _PasswordRecoveryState();
}

class _PasswordRecoveryState extends State<_PasswordRecovery> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _sent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run({required bool resetting}) async {
    final email = _email.text.trim();
    final code = _code.text.trim();
    if (!email.contains('@') ||
        (resetting && (code.isEmpty || _password.text.length < 6))) {
      setState(
        () => _error = resetting
            ? 'Enter the emailed code and a password of at least six characters.'
            : 'Enter your campus email.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (resetting) {
        await widget.repository.resetPassword(email, code, _password.text);
        if (mounted) Navigator.pop(context, true);
      } else {
        await widget.repository.requestPasswordReset(email);
        if (mounted) {
          setState(() {
            _sent = true;
            _code.clear();
          });
        }
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ReporterException
              ? error.message
              : 'Could not connect. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: reporterHeader(
      'Reset password',
      'Campus account recovery',
      onBack: () => Navigator.maybePop(context),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            enabled: !_busy && !_sent,
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'Campus email'),
          ),
          const SizedBox(height: 12),
          if (_sent) ...[
            const Text(
              'If the account is registered, check your email for a recovery code.',
              style: reporterCaption,
            ),
            const SizedBox(height: 12),
            TextField(
              enabled: !_busy,
              controller: _code,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Recovery code'),
            ),
            const SizedBox(height: 12),
            TextField(
              enabled: !_busy,
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password'),
            ),
            const SizedBox(height: 12),
          ],
          if (_error case final error?)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: _busy ? null : () => _run(resetting: _sent),
            child: Text(
              _busy
                  ? 'Please wait…'
                  : _sent
                  ? 'Change password'
                  : 'Send recovery code',
            ),
          ),
          if (_sent)
            TextButton(
              onPressed: _busy ? null : () => _run(resetting: false),
              child: const Text('Resend code'),
            ),
        ],
      ),
    ),
  );
}
