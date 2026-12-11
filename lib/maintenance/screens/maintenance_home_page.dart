import 'package:flutter/material.dart';

import '../../shared/screens/login_screen.dart';
import '../../shared/services/supabase_auth_service.dart';

class MaintenanceHomePage extends StatelessWidget {
  const MaintenanceHomePage({super.key});

  Future<void> _back(BuildContext context) async {
    final navigator = Navigator.of(context);
    await SupabaseAuthService.instance.signOut();
    navigator.pushReplacement(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: BackButton(onPressed: () => _back(context)),
    ),
    body: const Center(child: Text('Maintenance page coming soon')),
  );
}
