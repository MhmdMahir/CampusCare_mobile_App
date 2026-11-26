import 'package:flutter/material.dart';

import '../models/app_user.dart';
import '../repositories/repositories.dart';

import '../../stub/sample_data.dart';

import 'login_screen.dart';
import '../services/supabase_auth_service.dart';
import '../widgets/widgets.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You’ll need to sign in again to manage reports.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    if (SupabaseAuthService.isConfigured) {
      await SupabaseAuthService.instance.signOut();
    }
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          tabAppBar(context, 'Profile'),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: DbBuilder(
                load: () async => (await Repos.users.getByEmail(
                  SupabaseAuthService.instance.currentUser?.email ?? adminEmail,
                ))!,
                builder: (context, me) => Column(
                  children: [
                    AvatarHeader(me.name, me.email),
                    const SizedBox(height: 16),
                    DetailRow('Name', me.name),
                    DetailRow('Email', me.email),
                    DetailRow('Role', me.role.label),
                    if (me.campusId != null)
                      DetailRow(
                        me.role == UserRole.student ? 'Student ID' : 'Staff ID',
                        me.campusId!,
                      ),
                  ],
                ),
              ),
            ),
          ),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(40),
                  ),
                  onPressed: () => _logout(context),
                  child: const Text('Log out'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
