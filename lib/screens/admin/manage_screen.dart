import 'package:flutter/material.dart';

import 'category_form_screen.dart';
import 'category_list_screen.dart';
import 'venue_form_screen.dart';
import 'venue_list_screen.dart';
import 'widgets.dart';

/// Manage tab: segmented switch between categories and venues, FAB adds one.
class ManageScreen extends StatefulWidget {
  const ManageScreen({super.key});

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  bool _venues = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton(
        tooltip: _venues ? 'Add venue' : 'Add category',
        onPressed: () => push(
          context,
          _venues ? const VenueFormScreen() : const CategoryFormScreen(),
        ),
        child: const Icon(Icons.add),
      ),
      body: NestedScrollView(
        headerSliverBuilder: (_, _) => [
          const SliverAppBar(pinned: true, title: Text('Manage')),
        ],
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: false, label: Text('Categories')),
                    ButtonSegment(value: true, label: Text('Venues')),
                  ],
                  selected: {_venues},
                  onSelectionChanged: (s) => setState(() => _venues = s.first),
                ),
              ),
            ),
            Expanded(
              child: _venues
                  ? const VenueListScreen()
                  : const CategoryListScreen(),
            ),
          ],
        ),
      ),
    );
  }
}
