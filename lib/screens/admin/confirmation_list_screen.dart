import 'package:flutter/material.dart';

import 'create_account_result_screen.dart';
import 'widgets.dart';

/// Preview of parsed CSV rows before accounts are created.
class ConfirmationListScreen extends StatelessWidget {
  const ConfirmationListScreen({super.key});

  // Sample data from the Figma design. Replace with parsed CSV rows later.
  static const _rows = [
    ('Tan Mei Ling', 'tanml-wp23@student.tarc.edu.my', 'Student'),
    ('Ong Jia Hui', 'ongjh-wm24@student.tarc.edu.my', 'Student'),
    ('Ravi Kumar', 'ravi.k@tarc.edu.my', 'Maintenance'),
    ('(missing name)', 'row 9 · name is required', 'Error'),
    ('Chong Wai Kit', 'chongwk@tarc.edu.my', 'Staff'),
    ('Lee Xin Yi', 'leexy@tarc', 'Error'),
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Confirm accounts')),
      bottomNavigationBar: BottomActions(
        primary: 'Confirm & create 22 accounts',
        onPrimary: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CreateAccountResultScreen()),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Text(
              '22 accounts will be created · 2 rows will be skipped',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: FilteredList(
              hint: null,
              filters: const ['All (24)', 'Valid (22)', 'Errors (2)'],
              items: _rows,
              matches: (r, filter, _) => switch (filter) {
                'Valid (22)' => r.$3 != 'Error',
                'Errors (2)' => r.$3 == 'Error',
                _ => true,
              },
              itemBuilder: (context, r) =>
                  StatusTile(title: r.$1, subtitle: r.$2, status: r.$3),
            ),
          ),
        ],
      ),
    );
  }
}
