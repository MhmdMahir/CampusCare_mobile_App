import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/user_service.dart';
import '../widgets/info_row.dart';
import '../widgets/message_view.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.userId,
    required this.userService,
    this.onLogout,
    this.onTestReminder,
  });

  final String userId;
  final UserService userService;
  final VoidCallback? onLogout;
  final VoidCallback? onTestReminder;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  late Future<UserProfile> _profileFuture;
  late Future<int> _completedFuture;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _profileFuture = widget.userService.fetchProfile(widget.userId);
    _completedFuture = widget.userService.countCompletedTasks(widget.userId);
  }

  Future<void> _refresh() async {
    setState(_load);
    await Future.wait([_profileFuture, _completedFuture]);
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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

    try {
      await widget.userService.signOut();
    } catch (_) {}
    if (!mounted) return;

    if (widget.onLogout != null) {
      widget.onLogout!();
    } else {
      _showMessage('Signed out. The login screen will be connected later.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<UserProfile>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return MessageView(
                icon: Icons.person_off_outlined,
                title: 'Could not load your profile',
                message: '${snapshot.error}',
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return RefreshIndicator(
              onRefresh: _refresh,
              child: _buildContent(context, snapshot.data!),
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(BuildContext context, UserProfile profile) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 24),
      children: [
        Text('Profile', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 24),
        Center(
          child: CircleAvatar(
            radius: 40,
            backgroundColor: theme.colorScheme.primaryContainer,
            child: Text(
              profile.initials,
              style: theme.textTheme.headlineSmall,
            ),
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
        FutureBuilder<int>(
          future: _completedFuture,
          builder: (context, snapshot) => InfoRow(
            label: 'Tasks completed',
            value: snapshot.hasData ? '${snapshot.data}' : '–',
          ),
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
