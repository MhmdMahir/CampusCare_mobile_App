import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../offline/maintenance_offline.dart';
import '../services/user_service.dart';
import '../viewmodels/profile_view_model.dart';
import '../widgets/error_banner.dart';
import '../widgets/info_row.dart';
import '../widgets/message_view.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.userId,
    required this.userService,
    this.onLogout,
    this.onTestReminder,
    this.offline,
  });

  final String userId;
  final UserService userService;
  final VoidCallback? onLogout;
  final VoidCallback? onTestReminder;
  final MaintenanceOffline? offline;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late final ProfileViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = ProfileViewModel(
      userId: widget.userId,
      userService: widget.userService,
      offline: widget.offline ?? MaintenanceOffline.current,
    )..load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
            'You\'ll have to sign in again to access this app.'),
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
    if (confirmed != true || !mounted) return;

    await _vm.signOut();
    if (!mounted) return;
    if (widget.onLogout != null) {
      widget.onLogout!();
    } else {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Signed out. The login screen will be connected later.'),
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: _vm,
          builder: (context, _) {
            final profile = _vm.profile;
            if (profile == null) {
              if (_vm.error != null) {
                return MessageView(
                  icon: Icons.person_off_outlined,
                  title: 'Could not load your profile',
                  message: _vm.error!,
                  actionLabel: 'Try again',
                  onAction: _vm.load,
                );
              }
              return const Center(child: CircularProgressIndicator());
            }
            return RefreshIndicator(
              onRefresh: _vm.load,
              child: _buildContent(context, profile),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, UserProfile profile) {
    final theme = Theme.of(context);
    final completed = _vm.completedCount;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        if (_vm.error != null) ErrorBanner(message: _vm.error!, onRetry: _vm.load),
        Text('Profile', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(profile.initials, style: theme.textTheme.headlineSmall),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          profile.name,
          textAlign: TextAlign.center,
          style:
              theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
        ),
        Text(
          profile.email,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        InfoRow(label: 'Name', value: profile.name),
        InfoRow(label: 'Email', value: profile.email),
        InfoRow(label: 'Role', value: profile.roleLabel),
        InfoRow(label: 'Staff ID', value: profile.userId),
        InfoRow(
          label: 'Tasks completed',
          value: completed == null ? '–' : '$completed',
        ),
        const SizedBox(height: 32),
        if (widget.onTestReminder != null) ...[
          SizedBox(
            height: 48,
            child: OutlinedButton.icon(
              onPressed: widget.onTestReminder,
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Send test reminder'),
            ),
          ),
          const SizedBox(height: 12),
        ],
        SizedBox(
          height: 48,
          child: OutlinedButton(
            onPressed: _confirmLogout,
            child: const Text('Log out'),
          ),
        ),
      ],
    );
  }
}
