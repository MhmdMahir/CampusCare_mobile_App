import 'package:flutter/material.dart';

import '../../admin/screens/admin_main_page.dart';
import '../../admin/screens/widgets.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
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
            const TextField(
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: 'Email',
                hintText: 'name@tarc.edu.my',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 18),
            const TextField(
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {},
                child: const Text('Forgot password?'),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              // ponytail: no auth yet, goes straight to admin home
              onPressed: () => Navigator.pushReplacement(
                context,
                MaterialPageRoute(builder: (_) => const AdminMainPage()),
              ),
              child: const Text('Log in'),
            ),
          ],
        ),
      ),
    );
  }
}
