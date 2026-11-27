import 'package:flutter/material.dart';

import '../../../shared/repositories/repositories.dart';

import '../../../shared/models/report.dart';
import '../report_detail_screen.dart';
import '../../../shared/widgets/widgets.dart';

class AllReportsScreen extends StatelessWidget {
  const AllReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('All reports')),
      body: DbBuilder(
        pullToRefresh: true,
        load: () => Repos.reports.getAll(),
        builder: (context, reports) => FilteredList<Report>(
          hint: 'Search reports',
          scrollChips: true,
          filters: ['All', for (final s in ReportStatus.values) s.label],
          items: reports,
          matches: (r, filter, q) =>
              (filter == 'All' || r.status.label == filter) &&
              '${r.title} ${r.subtitle}'.toLowerCase().contains(q),
          itemBuilder: (context, r) => StatusTile(
            title: r.title,
            subtitle: r.subtitle,
            status: r.status.label,
            onTap: () => push(context, ReportDetailScreen(report: r)),
          ),
        ),
      ),
    );
  }
}
