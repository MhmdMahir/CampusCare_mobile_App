import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../admin/repositories/repositories.dart';
import '../../admin/screens/admin_main_page.dart';
import '../../admin/widgets/widgets.dart';
import '../../reporter/models/tarumt_campus.dart';
import '../../reporter/services/reporter_repository.dart';
import '../../reporter/views/reporter_home.dart';
import '../../reporter/widgets/reporter_design.dart';
import '../models/app_user.dart';
import '../services/supabase_auth_service.dart';
import '../../maintenance/maintenance_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _auth = SupabaseAuthService.instance;
  bool _loading = false;
  bool _showErrors = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final email = _auth.currentUser?.email;
    if (email != null) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _routeByRole(email, null).catchError((_) {}),
      );
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _open(Widget page) => Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => page),
  );

  Future<void> _routeByRole(String email, String? password) async {
    final user = await Repos.users.getByEmail(email);
    final role = user?.role;
    if (!mounted) return;
    if (role == UserRole.admin) return _open(const AdminMainPage());
    if (role == UserRole.maintenance) {
      final navigator = Navigator.of(context);
      return _open(
        MaintenanceShell(
          userId: user!.userId,
          userName: user.name,
          onLogout: () => navigator.pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (_) => false,
          ),
        ),
      );
    }
    if (role == UserRole.student || role == UserRole.staff) {
      if (password != null) await _openReporterHome(email, password);
      return;
    }
    setState(() => _error = 'This account can’t use the app.');
  }

  Future<void> _openReporterHome(String email, String password) async {
    final repository = SharedReporterRepository(
      SupabaseAuthService.url,
      SupabaseAuthService.publishableKey,
    );
    final reporter = await repository.signIn(email: email, password: password);
    final campus = await TarumtCampus.load();
    if (!mounted) return;
    final navigator = Navigator.of(context);
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => Theme(
          data: reporterTheme(),
          child: ReporterHome(
            campus: campus,
            repository: repository,
            reporter: reporter,
            onSignOut: () async {
              repository.signOut();
              await SupabaseAuthService.instance.signOut();
              navigator.pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginScreen()),
                (_) => false,
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _logIn() async {
    final email = _email.text.trim();
    if (email.isEmpty || _password.text.isEmpty) {
      return setState(() => _showErrors = true);
    }
    if (!SupabaseAuthService.isConfigured) {
      return setState(() {
        _error = 'Supabase isn’t set up.';
      });
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final user = await _auth.signIn(email: email, password: _password.text);
      await _routeByRole(user.email ?? email, _password.text);
    } on AuthException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on ReporterException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Can’t reach the server. Check your connection.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_email.text.trim().isEmpty) {
      return setState(() => _showErrors = true);
    }
    try {
      await _auth.sendPasswordReset(_email.text);
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Password reset link sent to your email.'),
        ),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Couldn’t send the reset link. Try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: AutofillGroup(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              const SizedBox(height: 80),
              const PhotoPlaceholder(label: 'App logo', height: 120),
              const SizedBox(height: 32),
              Text('Campus Facility Report', style: text.headlineMedium),
              const SizedBox(height: 12),
              Text('Sign in with your campus account', style: text.bodyMedium),
              const SizedBox(height: 30),
              TextField(
                controller: _email,
                enabled: !_loading,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.email],
                decoration: InputDecoration(
                  labelText: 'Email',
                  hintText: 'name@tarc.edu.my',
                  errorText: _showErrors && _email.text.trim().isEmpty
                      ? 'Enter your email'
                      : null,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _password,
                enabled: !_loading,
                obscureText: true,
                textInputAction: TextInputAction.done,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _logIn(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  errorText: _showErrors && _password.text.isEmpty
                      ? 'Enter your password'
                      : _error,
                  border: const OutlineInputBorder(),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _loading || !SupabaseAuthService.isConfigured
                      ? null
                      : _forgotPassword,
                  child: const Text('Forgot password?'),
                ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _loading ? null : _logIn,
                child: _loading
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
