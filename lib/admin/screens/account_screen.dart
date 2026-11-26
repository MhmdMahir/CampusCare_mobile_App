import 'package:flutter/material.dart';

import 'user_list_screen.dart';

/// Account tab. The tab's content is the user list.
class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context) => const UserListScreen();
}
