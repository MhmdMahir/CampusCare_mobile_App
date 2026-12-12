import 'package:flutter/material.dart';

import '../../view_models/review_view_model.dart';
import '../../models/report.dart';
import '../../models/task.dart';
import '../../view_models/reject_reason_view_model.dart';
import '../../widgets/widgets.dart';

const reportRejectReasons = [
  'Duplicate report',
  'Not a facility issue',
  'Not enough detail',
  'Other',
];

const taskRejectReasons = [
  'Issue not fixed',
  'Work incomplete',
  'Proof photo unclear',
  'Other',
];

class RejectReasonFormScreen extends StatefulWidget {
  const RejectReasonFormScreen({
    super.key,
    required this.title,
    required this.summary,
    required this.reasons,
    required this.detailsHint,
    required this.helper,
    required this.submitLabel,
    required this.doneMessage,
    required this.onSubmit,
  });

  RejectReasonFormScreen.report(Report r, {super.key})
    : title = 'Reject report',
      summary = (r.title, '${r.location} · ${r.reporterName ?? r.reporterId}'),
      reasons = reportRejectReasons,
      detailsHint = 'Explain why this report is rejected',
      helper = 'The reporter will see this reason.',
      submitLabel = 'Submit rejection',
      doneMessage = 'Report rejected.',
      onSubmit = ((reason) =>
          const ReviewViewModel().rejectReport(r.id, reason));

  RejectReasonFormScreen.task(Task t, {super.key})
    : title = 'Reject task',
      summary = (t.heading, '${t.assigneeLabel} · ${t.location ?? ''}'),
      reasons = taskRejectReasons,
      detailsHint = 'What still needs to be fixed?',
      helper = 'The task goes back to the maintenance staff.',
      submitLabel = 'Send back',
      doneMessage = 'Task sent back for rework.',
      onSubmit = ((reason) => const ReviewViewModel().rejectTask(t.id, reason));

  final String title, detailsHint, helper, submitLabel, doneMessage;
  final (String, String) summary;
  final List<String> reasons;

  final Future<void> Function(String reason) onSubmit;

  @override
  State<RejectReasonFormScreen> createState() => _RejectReasonFormScreenState();
}

class _RejectReasonFormScreenState extends State<RejectReasonFormScreen> {
  late final _model = RejectReasonViewModel(widget.onSubmit);
  final _details = TextEditingController();

  @override
  void dispose() {
    _model.dispose();
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final messenger = ScaffoldMessenger.of(context);
    if (!await _model.submit(_details.text) || !mounted) return;
    Navigator.popUntil(context, (r) => r.isFirst);
    messenger.showSnackBar(SnackBar(content: Text(widget.doneMessage)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) => _body(context),
    );
  }

  Widget _body(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      bottomNavigationBar: BottomActions(
        primary: widget.submitLabel,
        onPrimary: _submit,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        children: [
          SummaryCard(widget.summary.$1, widget.summary.$2),
          const SizedBox(height: 18),
          DropdownMenu<String>(
            expandedInsets: EdgeInsets.zero,
            label: const Text('Reason'),
            hintText: 'Select a reason',
            errorText: _model.showError && _model.reason == null
                ? 'Choose a reason'
                : null,
            onSelected: _model.setReason,
            dropdownMenuEntries: [
              for (final r in widget.reasons)
                DropdownMenuEntry(value: r, label: r),
            ],
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _details,
            minLines: 4,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: 'Details',
              hintText: widget.detailsHint,
              helperText: widget.helper,
              alignLabelWithHint: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
