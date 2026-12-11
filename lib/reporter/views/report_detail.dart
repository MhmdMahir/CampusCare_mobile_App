import 'package:flutter/material.dart';

import '../models/campus_reports.dart';
import '../services/reporter_repository.dart';
import '../view_models/report_detail_view_model.dart';
import '../repositories/offline_reporter_repository.dart';
import '../models/pending_operation.dart';
import '../widgets/reporter_design.dart';

enum ReportDetailAction { reports, map }

IconData statusIcon(ReportStatus status) => switch (status) {
  ReportStatus.pending => Icons.schedule,
  ReportStatus.inProgress => Icons.build_outlined,
  ReportStatus.invalid => Icons.cancel_outlined,
  ReportStatus.resolved => Icons.check_circle_outline,
};

String reportDate(BuildContext context, DateTime date) {
  final localizations = MaterialLocalizations.of(context);
  final local = date.toLocal();
  return '${localizations.formatMediumDate(local)} · '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}

class ReportDetail extends StatefulWidget {
  const ReportDetail({
    super.key,
    required this.report,
    required this.repository,
    this.fromMap = false,
    this.hasCampusMap = true,
  });
  final CampusReport report;
  final ReporterRepository repository;
  final bool fromMap;
  final bool hasCampusMap;

  @override
  State<ReportDetail> createState() => _ReportDetailState();
}

class _ReportDetailState extends State<ReportDetail> {
  late final _model = ReportDetailViewModel(widget.repository, widget.report);
  CampusReport get _report => _model.report;
  Future<void> _refresh() => _model.refresh();

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _feedback() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => _FeedbackPage(onSave: _model.saveFeedback),
      ),
    );
    if (!mounted || saved != true) return;
    final queued = widget.repository is OfflineReporterRepository;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          queued
              ? 'Feedback saved. It will sync when connected.'
              : 'Feedback submitted.',
        ),
      ),
    );
    await _model.feedbackSaved();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => _screen(context),
  );

  Widget _screen(BuildContext context) {
    if (_model.unavailable) {
      return Scaffold(
        appBar: reporterHeader(
          'Report details',
          'Report unavailable',
          onBack: () => Navigator.maybePop(context),
        ),
        body: const Center(child: Text('This report is no longer available.')),
      );
    }
    if (widget.fromMap) return _mapDetails(context);
    final reference = reportReference(_report.draft.id);
    final (title, subtitle) = switch (_report.status) {
      ReportStatus.invalid => ('Report details', '$reference · Review outcome'),
      ReportStatus.resolved => (
        'Report resolved',
        '$reference · Issue completed',
      ),
      _ => ('Report details', '$reference · Track progress'),
    };
    final content = switch (_report.status) {
      ReportStatus.invalid => _rejected(),
      ReportStatus.resolved => _resolved(),
      _ => _tracking(context),
    };
    return Scaffold(
      appBar: reporterHeader(
        title,
        subtitle,
        onBack: () => Navigator.maybePop(context),
        actions: [
          IconButton(
            tooltip: 'Refresh report',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 23, 16, 28),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              if (_model.error case final error?)
                Text(
                  error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              for (final operation in _model.pending)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: ReporterCard(
                    color: reporterTint,
                    child: Text(
                      operation.error == null
                          ? (operation.kind == SyncOperationKind.report
                                ? 'Report saved on this device · Waiting to sync'
                                : 'Feedback saved on this device · Waiting to sync')
                          : '${operation.error} Open Synchronization from Home to retry or discard.',
                      style: reporterCaption,
                    ),
                  ),
                ),
              ...content,
              const SizedBox(height: 14),
              _reportInformation(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _mapDetails(BuildContext context) {
    final draft = _report.draft;
    final message = switch (_report.status) {
      ReportStatus.pending => 'Awaiting administrator review.',
      ReportStatus.inProgress => 'Maintenance work is currently underway.',
      ReportStatus.invalid =>
        _report.updates.last.note ?? 'This report was rejected.',
      ReportStatus.resolved => 'The issue has been resolved.',
    };
    return Scaffold(
      appBar: reporterHeader(
        'Report details',
        reportReference(draft.id),
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _attachments(placeholder: true),
              const SizedBox(height: 20),
              Text(draft.title, style: reporterTitle),
              const SizedBox(height: 12),
              Text(draft.details),
              const SizedBox(height: 28),
              ReporterCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Category', style: reporterCaption),
                      trailing: Text(draft.category),
                    ),
                    const Divider(height: 1),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        spacing: 12,
                        children: [
                          const Text('Location', style: reporterCaption),
                          Expanded(
                            child: Text(draft.venue, textAlign: TextAlign.end),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 25),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(_report.status, uppercase: false),
              ),
              const SizedBox(height: 12),
              Text(message, style: reporterCaption),
              const SizedBox(height: 20),
              FilledButton.tonal(
                onPressed: () async {
                  final action = await Navigator.push<ReportDetailAction>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDetail(
                        report: _report,
                        repository: widget.repository,
                        hasCampusMap: widget.hasCampusMap,
                      ),
                    ),
                  );
                  if (!context.mounted) return;
                  if (action != null) {
                    Navigator.pop(context, action);
                  } else {
                    await _refresh();
                  }
                },
                child: const Text('View report progress'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _summary({bool statusFirst = false}) => ReporterCard(
    child: SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          if (statusFirst) StatusPill(_report.status),
          Text(_report.draft.title, style: reporterTitle),
          Text(_report.draft.venue, style: reporterCaption),
          if (!statusFirst) StatusPill(_report.status),
        ],
      ),
    ),
  );

  List<Widget> _tracking(BuildContext context) {
    final approval = _report.updates
        .where((event) => event.status == ReportStatus.inProgress)
        .firstOrNull;
    return [
      _summary(),
      const SizedBox(height: 26),
      const Text('Progress timeline', style: reporterTitle),
      const SizedBox(height: 14),
      _TimelineRow(
        title: 'Report submitted',
        subtitle: reportDate(context, _report.updates.first.date),
        complete: true,
      ),
      _TimelineRow(
        title: 'Approved by admin',
        subtitle: approval == null
            ? 'Awaiting administrator review'
            : reportDate(context, approval.date),
        complete: approval != null,
      ),
      _TimelineRow(
        title: 'Maintenance in progress',
        subtitle:
            approval?.note ??
            (approval == null ? null : 'Assigned to maintenance team'),
        current: approval != null,
      ),
      const _TimelineRow(title: 'Resolved', last: true),
      const SizedBox(height: 15),
      FilledButton.tonal(
        onPressed: () => Navigator.pop(context, ReportDetailAction.reports),
        child: const Text('Back to my reports'),
      ),
    ];
  }

  List<Widget> _rejected() {
    final (background, foreground) = statusColors(ReportStatus.invalid);
    return [
      _summary(statusFirst: true),
      const SizedBox(height: 32),
      const Text('Why was this report rejected?', style: reporterTitle),
      const SizedBox(height: 14),
      ReporterCard(
        color: background,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 14,
          children: [
            Text(
              'Admin response',
              style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            ),
            Text(_report.updates.last.note ?? 'No reason was provided.'),
          ],
        ),
      ),
      const SizedBox(height: 22),
      const Text(
        'You can view your other reports at any time.',
        style: reporterCaption,
      ),
      const SizedBox(height: 28),
      FilledButton(
        onPressed: () => Navigator.pop(context, ReportDetailAction.reports),
        child: const Text('Go to my reports'),
      ),
    ];
  }

  List<Widget> _resolved() => [
    const Center(child: ReportSuccessIcon()),
    const SizedBox(height: 24),
    const Text(
      'Issue resolved',
      textAlign: TextAlign.center,
      style: reporterTitle,
    ),
    const SizedBox(height: 16),
    Text(
      _report.updates.last.note ??
          'The maintenance team has completed the repair for your reported issue.',
      textAlign: TextAlign.center,
      style: reporterCaption,
    ),
    const SizedBox(height: 30),
    _summary(),
    const SizedBox(height: 28),
    if (_report.feedback case final feedback?)
      ReporterCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            const Text('Your feedback', style: reporterTitle),
            Text('${feedback.rating} of 5'),
            if (_report.feedbackAt case final submitted?)
              Text(reportDate(context, submitted), style: reporterCaption),
            if (feedback.comment.isNotEmpty) Text(feedback.comment),
          ],
        ),
      )
    else if (widget.repository case OfflineReporterRepository(
      directTables: true,
    ))
      const Text(
        'Feedback is unavailable for this database.',
        style: reporterCaption,
      )
    else ...[
      FilledButton(onPressed: _feedback, child: const Text('Give feedback')),
      TextButton(
        onPressed: () => Navigator.pop(context, ReportDetailAction.reports),
        child: const Text('Not now'),
      ),
    ],
  ];

  Widget _reportInformation() => ReporterCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        const Text('Issue information', style: reporterTitle),
        Text(_report.draft.category, style: reporterCaption),
        Text(_report.draft.details),
        _attachments(),
        if (widget.hasCampusMap)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => Navigator.pop(context, ReportDetailAction.map),
              icon: const Icon(Icons.place_outlined),
              label: const Text('Show on campus map'),
            ),
          ),
      ],
    ),
  );

  Widget _attachments({bool placeholder = false}) => FutureBuilder(
    future: _model.photos,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const LinearProgressIndicator();
      }
      if (snapshot.hasError) {
        return TextButton.icon(
          onPressed: () => _model.retryPhotos(),
          icon: const Icon(Icons.refresh),
          label: const Text('Retry loading photos'),
        );
      }
      final photos = snapshot.data ?? const [];
      if (photos.isNotEmpty) return ReportPhotoStrip(photos: photos);
      return placeholder
          ? const ReporterCard(
              color: Color(0xffe7f3fd),
              child: SizedBox(
                height: 106,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 14,
                  children: [
                    Icon(
                      Icons.image_outlined,
                      color: Color(0xff087ccc),
                      size: 32,
                    ),
                    Text('No issue photo attached', style: reporterCaption),
                  ],
                ),
              ),
            )
          : const SizedBox.shrink();
    },
  );
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.title,
    this.subtitle,
    this.complete = false,
    this.current = false,
    this.last = false,
  });

  final String title;
  final String? subtitle;
  final bool complete;
  final bool current;
  final bool last;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        SizedBox(
          width: 34,
          child: Column(
            children: [
              CircleAvatar(
                radius: 14,
                backgroundColor: complete ? reporterSuccess : reporterTint,
                child: Icon(
                  complete
                      ? Icons.check
                      : current
                      ? Icons.circle
                      : Icons.circle_outlined,
                  color: complete ? reporterSuccessInk : reporterPrimary,
                  size: current ? 6 : 14,
                ),
              ),
              if (!last)
                Expanded(child: Container(width: 2, color: reporterOutline)),
            ],
          ),
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 5, bottom: last ? 4 : 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 7,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: complete || current ? reporterInk : reporterMuted,
                  ),
                ),
                if (subtitle case final subtitle?)
                  Text(subtitle, style: reporterCaption),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _FeedbackPage extends StatefulWidget {
  const _FeedbackPage({required this.onSave});
  final Future<void> Function(ResolutionFeedback) onSave;

  @override
  State<_FeedbackPage> createState() => _FeedbackPageState();
}

class _FeedbackPageState extends State<_FeedbackPage> {
  final _comment = TextEditingController();
  late final _model = FeedbackViewModel(widget.onSave);
  @override
  void dispose() {
    _comment.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) => _form(context, _model),
  );

  Widget _form(BuildContext context, FeedbackViewModel model) => PopScope(
    canPop: !model.saving,
    child: Scaffold(
      appBar: reporterHeader(
        'Report feedback',
        'Optional · Help us improve',
        onBack: model.saving ? null : () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const SizedBox(height: 14),
            const Text('How was the resolution?', style: reporterTitle),
            const SizedBox(height: 24),
            ReporterCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: [
                  const Text(
                    'Rate your experience',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Row(
                    children: [
                      for (var star = 1; star <= 5; star++)
                        Expanded(
                          child: IconButton(
                            tooltip: 'Rate $star of 5',
                            onPressed: model.saving
                                ? null
                                : () => model.selectRating(star),
                            color: reporterPrimary,
                            icon: Icon(
                              star <= model.rating
                                  ? Icons.star
                                  : Icons.star_border,
                              size: 28,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              'Any comments? (optional)',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _comment,
              enabled: !model.saving,
              minLines: 5,
              maxLines: 7,
              maxLength: 1000,
              decoration: const InputDecoration(
                hintText: 'Share anything we could improve…',
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'Your feedback helps improve campus facilities and maintenance services.',
              style: reporterCaption,
            ),
            if (model.error case final error?)
              Text(
                error,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: model.rating == 0 || model.saving
                  ? null
                  : () async {
                      final saved = await model.submit(_comment.text);
                      if (context.mounted && saved) {
                        Navigator.pop(context, true);
                      }
                    },
              child: Text(model.saving ? 'Saving…' : 'Submit feedback'),
            ),
            TextButton(
              onPressed: model.saving ? null : () => Navigator.pop(context),
              child: const Text('Skip feedback'),
            ),
          ],
        ),
      ),
    ),
  );
}
