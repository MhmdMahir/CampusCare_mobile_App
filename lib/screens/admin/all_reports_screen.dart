import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'report_detail_screen.dart';
import 'widgets.dart';

class AllReportsScreen extends StatelessWidget {
  const AllReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All reports')),
      body: FilteredList(
        hint: 'Search reports',
        filters: const ['All', 'Pending', 'Approved', 'Rejected'],
        items: allReports,
        matches: (r, filter, q) =>
            (filter == 'All' || r.$3 == filter) &&
            '${r.$1} ${r.$2}'.toLowerCase().contains(q),
        itemBuilder: (context, r) => StatusTile(
          title: r.$1,
          subtitle: r.$2,
          status: r.$3,
          onTap: () => push(context, const ReportDetailScreen()),
        ),
      ),
    );
  }
}
