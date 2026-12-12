import 'package:flutter/material.dart';

import '../repositories/repositories.dart';
import '../view_models/admin_session_view_model.dart';
import '../../shared/screens/login_screen.dart';
import '../../shared/services/supabase_auth_service.dart';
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
    await SupabaseAuthService.instance.signOut();
    if (context.mounted) {
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
    await AdminSessionViewModel().stop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: tabAppBar(context, 'Profile'),
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverToBoxAdapter(
              child: DbBuilder(
                load: () async => (await Repos.users.getByEmail(
                  SupabaseAuthService.instance.currentUser!.email!,
                ))!,
                builder: (context, me) => Column(
                  children: [
                    AvatarHeader(me.name, me.email),
                    const SizedBox(height: 16),
                    DetailRow('Name', me.name),
                    DetailRow('Email', me.email),
                    DetailRow('Role', me.role.label),
                    DetailRow('ID', me.userId),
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
                child: OnlineOnly(
                  builder: (context, online) => Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(40),
                        ),
                        onPressed: online ? () => _logout(context) : null,
                        child: const Text('Log out'),
                      ),
                      if (!online)
                        const Text('Connect to the internet to log out.'),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
