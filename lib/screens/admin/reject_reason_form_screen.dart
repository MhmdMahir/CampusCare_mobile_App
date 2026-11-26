import 'package:flutter/material.dart';

import '../../stub/sample_data.dart';

import 'widgets.dart';

/// Reject form shared by reports and tasks. Use the named constructors.
class RejectReasonFormScreen extends StatelessWidget {
  const RejectReasonFormScreen({
    super.key,
    required this.title,
    required this.summary,
    required this.reasons,
    required this.detailsHint,
    required this.helper,
    required this.submitLabel,
  });

  const RejectReasonFormScreen.report({super.key})
    : title = 'Reject report',
      summary = rejectReportSummary,
      reasons = reportRejectReasons,
      detailsHint = 'Explain why this report is rejected',
      helper = 'The reporter will see this reason.',
      submitLabel = 'Submit rejection';

  const RejectReasonFormScreen.task({super.key})
    : title = 'Reject task',
      summary = rejectTaskSummary,
      reasons = taskRejectReasons,
      detailsHint = 'What still needs to be fixed?',
      helper = 'The task goes back to the maintenance staff.',
      submitLabel = 'Send back';

  final String title, detailsHint, helper, submitLabel;
  final (String, String) summary; // (title, subtitle)
  final List<String> reasons;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      bottomNavigationBar: BottomActions(
        primary: submitLabel,
        onPrimary: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(summary.$1, summary.$2),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Reason'),
            hintText: 'Select a reason',
            dropdownMenuEntries: [
              for (final r in reasons) DropdownMenuEntry(value: r, label: r),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Details',
              hintText: detailsHint,
              helperText: helper,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
