import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../admin/repositories/repositories.dart';
import '../../admin/screens/admin_main_page.dart';
import '../../reporter/models/campus_reports.dart';
import '../../reporter/models/tarumt_campus.dart';
import '../../reporter/repositories/offline_reporter_repository.dart';
import '../../reporter/services/reporter_repository.dart';
import '../../reporter/view_models/reporter_session_view_model.dart';
import '../../reporter/widgets/reporter_design.dart';
import '../../reporter/views/reporter_home.dart';
import '../../reporter/views/registration_page.dart';
import '../models/app_user.dart';
import '../services/supabase_auth_service.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key, this.campus, required this.repository});

  final TarumtCampus? campus;
  final ReporterRepository repository;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => ReporterSessionViewModel(repository),
    child: Consumer<ReporterSessionViewModel>(
      builder: (context, model, _) {
        if (model.restoring) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Restoring session',
              ),
            ),
          );
        }
        if (model.reporter case final reporter?) {
          final home = ReporterHome(
            key: ValueKey(reporter.id),
            campus: campus,
            repository: repository,
            reporter: reporter,
            onSignOut: model.signOut,
          );
          if (repository is OfflineReporterRepository) {
            return _ReporterNavigator(key: ValueKey(reporter.id), home: home);
          }
          return home;
        }
        return _ReporterSignIn(repository: repository, model: model);
      },
    ),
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

  Future<void> _openAdmin() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Theme(
        data: ThemeData(colorScheme: .fromSeed(seedColor: Colors.deepPurple)),
        child: const AdminMainPage(),
      ),
    ),
  );

  Future<void> _openMaintenance() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => const Scaffold(body: Center(child: Text('lal'))),
    ),
  );

  Future<UserRole?> _privilegedRole(String email, String password) async {
    try {
      await SupabaseAuthService.instance.signIn(
        email: email,
        password: password,
      );
      final role = (await Repos.users.getByEmail(email))?.role;
      if (role == UserRole.admin || role == UserRole.maintenance) return role;
      await SupabaseAuthService.instance.signOut();
    } catch (_) {}
    return null;
  }

  Future<void> _signIn([ReporterRole role = ReporterRole.student]) async {
    final email = _email.text.trim();
    final password = _password.text;
    if (!widget.repository.isDemo) {
      if (email.isEmpty && password.isEmpty) return _openAdmin();
      if (email.isNotEmpty &&
          password.isNotEmpty &&
          SupabaseAuthService.isConfigured) {
        final privileged = await _privilegedRole(email, password);
        if (privileged == UserRole.admin) return _openAdmin();
        if (privileged == UserRole.maintenance) return _openMaintenance();
      }
    }
    return widget.model.signIn(email, password, role);
  }

  void _forgotPassword(ReporterAccountActions repository) {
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
                  if (repository is ReporterAccountActions)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _loading
                            ? null
                            : () => _forgotPassword(
                                repository as ReporterAccountActions,
                              ),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: _loading ? null : _signIn,
                    child: Text(_loading ? 'Signing in…' : 'Sign in'),
                  ),
                  if (repository is ReporterAccountActions)
                    TextButton(
                      onPressed: _loading
                          ? null
                          : () async {
                              final registered = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => RegistrationPage(
                                    accounts:
                                        repository as ReporterAccountActions,
                                    initialEmail: _email.text.trim(),
                                  ),
                                ),
                              );
                              if (!context.mounted || registered != true) {
                                return;
                              }
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Registration requested. Follow any confirmation email and ask your campus administrator to enable your profile.',
                                  ),
                                ),
                              );
                            },
                      child: const Text('Create an account'),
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
  final ReporterAccountActions repository;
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
