import 'package:flutter/material.dart';

import '../../../shared/models/report.dart';
import 'create_task_form_screen.dart';
import 'reject_reason_form_screen.dart';
import '../report_detail_screen.dart';
import '../../widgets/widgets.dart';

class PendingReportDetailScreen extends StatelessWidget {
  const PendingReportDetailScreen({super.key, required this.report});
  final Report report;

  @override
  Widget build(BuildContext context) => ReportDetailScreen(
    report: report,
    title: 'Review report',
    bottomBar: BottomActions(
      onlineOnly: true,
      secondary: 'Reject',
      onSecondary: () => push(context, RejectReasonFormScreen.report(report)),
      primary: 'Approve',
      onPrimary: () => push(context, CreateTaskFormScreen(report: report)),
    ),
  );
}
