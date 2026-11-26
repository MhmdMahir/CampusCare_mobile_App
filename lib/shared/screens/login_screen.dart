import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../admin/screens/admin_main_page.dart';
import '../../admin/screens/widgets.dart';
import '../services/supabase_auth_service.dart';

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
  String? _error; // message from Supabase, e.g. "Invalid login credentials"

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _goHome() => Navigator.pushReplacement(
    context,
    MaterialPageRoute(builder: (_) => const AdminMainPage()),
  );

  Future<void> _logIn() async {
    final email = _email.text.trim();
    // ponytail: both fields empty → stub login straight to the admin home
    // (local sample data). Remove before release.
    if (email.isEmpty && _password.text.isEmpty) return _goHome();

    if (email.isEmpty || _password.text.isEmpty) {
      return setState(() => _showErrors = true);
    }
    if (!SupabaseAuthService.isConfigured) {
      return setState(() {
        _error =
            'Supabase isn’t set up. Leave both fields empty to use the stub.';
      });
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _auth.signIn(email: _email.text, password: _password.text);
      if (mounted) _goHome();
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (_) {
      setState(() => _error = 'Can’t reach the server. Check your connection.');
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
