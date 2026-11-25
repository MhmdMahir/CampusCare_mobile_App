import 'package:flutter/material.dart';

import 'create_task_form_screen.dart';
import 'reject_reason_form_screen.dart';
import 'report_detail_screen.dart';
import 'widgets.dart';

class PendingReportDetailScreen extends StatelessWidget {
  const PendingReportDetailScreen({super.key});

  @override
  Widget build(BuildContext context) => ReportDetailScreen(
    title: 'Review report',
    status: 'Pending',
    bottomBar: BottomActions(
      secondary: 'Reject',
      onSecondary: () => push(context, RejectReasonFormScreen.report()),
      primary: 'Approve',
      onPrimary: () => push(context, const CreateTaskFormScreen()),
    ),
  );
}
