import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:uuid/uuid.dart';

import 'campus_issue_map.dart';
import 'campus_reports.dart';
import 'report_detail.dart';
import 'reporter_design.dart';
import 'reporter_repository.dart';
import 'tarumt_campus.dart';

typedef ReportSubmission = ({
  ReportDraft draft,
  ReportDetailAction? destination,
});

enum _ReportStep { issue, location, details, review, submitted }

class ReportForm extends StatefulWidget {
  const ReportForm({
    super.key,
    required this.campus,
    required this.repository,
    this.initialPoint,
    this.initialVenue,
  });

  final TarumtCampus campus;
  final ReporterRepository repository;
  final LatLng? initialPoint;
  final CampusVenue? initialVenue;

  @override
  State<ReportForm> createState() => _ReportFormState();
}

class _ReportFormState extends State<ReportForm> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _details = TextEditingController();
  final _customVenue = TextEditingController();
  final _room = TextEditingController();
  final _id = const Uuid().v4();
  final _photos = <String>[];
  _ReportStep _step = _ReportStep.issue;
  String? _category;
  String? _floor;
  CampusVenue? _venue;
  LatLng? _point;
  String? _error;
  bool _saving = false;
  bool _picking = false;
  CampusReport? _submitted;

  @override
  void initState() {
    super.initState();
    _venue = widget.initialVenue;
    _point = widget.initialPoint ?? _venue?.point;
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _customVenue.dispose();
    _room.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  String get _venueName => _venue?.name ?? _customVenue.text.trim();

  String get _location => [
    _venueName,
    ?_floor,
    if (_room.text.trim().isNotEmpty) _room.text.trim(),
  ].where((part) => part.isNotEmpty).join(' · ');

  void _go(_ReportStep step) {
    FocusScope.of(context).unfocus();
    setState(() {
      _step = step;
      _error = null;
    });
  }

  void _back() {
    if (_saving) return;
    if (_step == _ReportStep.issue || _step == _ReportStep.submitted) {
      Navigator.pop(
        context,
        _submitted == null
            ? null
            : (
                draft: _submitted!.draft,
                destination: null as ReportDetailAction?,
              ),
      );
    } else {
      _go(_ReportStep.values[_step.index - 1]);
    }
  }

  void _next() {
    if (!_form.currentState!.validate()) return;
    if (_step == _ReportStep.location &&
        (_point == null || !widget.campus.contains(_point!))) {
      setState(
        () => _error = 'Select a venue or choose a location on the campus map.',
      );
      return;
    }
    if (_step == _ReportStep.location && _location.length > 120) {
      setState(
        () => _error = 'Use a shorter location name or room description.',
      );
      return;
    }
    _go(_ReportStep.values[_step.index + 1]);
  }

  Future<void> _chooseVenue() async {
    final selected = await Navigator.push<CampusVenue>(
      context,
      MaterialPageRoute(
        builder: (_) => _VenuePicker(venues: widget.campus.venues),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        _venue = selected;
        _point = selected.point;
        _error = null;
      });
    }
  }

  Future<void> _choosePin() async {
    final selected = await Navigator.push<CampusSelection>(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: reporterHeader(
            'Campus Issue Map',
            'Choose a campus location',
            onBack: () => Navigator.maybePop(context),
          ),
          body: SafeArea(
            child: CampusIssueMap(
              campus: widget.campus,
              initialPoint: _point,
              pickOnly: true,
            ),
          ),
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        _point = selected.point;
        _venue = selected.venue;
        _error = null;
      });
    }
  }

  Future<void> _addPhotos() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final selected = await ImagePicker().pickMultiImage(
        limit: 3 - _photos.length,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 80,
        requestFullMetadata: false,
      );
      final accepted = <String>[];
      var skipped = false;
      for (final file in selected.take(3 - _photos.length)) {
        if (await file.length() > 1048576) {
          skipped = true;
          continue;
        }
        final bytes = await file.readAsBytes();
        final encoded = base64Encode(bytes);
        if (bytes.length < 12 ||
            !(encoded.startsWith('/9j/') ||
                encoded.startsWith('iVBORw0KGgo'))) {
          skipped = true;
          continue;
        }
        accepted.add(encoded);
      }
      if (mounted) {
        setState(() {
          _photos.addAll(accepted);
          if (skipped) _error = 'Choose JPG or PNG photos up to 1 MB each.';
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not open photos. Try again.');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final draft = ReportDraft(
      id: _id,
      category: _category!,
      venue: _location,
      point: _point!,
      title: _title.text.trim(),
      details: _details.text.trim(),
      photos: List.unmodifiable(_photos),
    );
    try {
      await widget.repository.submit(draft);
      if (!mounted) return;
      _submitted = CampusReport(draft, [
        (status: ReportStatus.pending, date: DateTime.now(), note: null),
      ]);
      _go(_ReportStep.submitted);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ReporterException
              ? error.message
              : 'Could not save the report. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _viewReport() async {
    final destination = await Navigator.push<ReportDetailAction>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ReportDetail(report: _submitted!, repository: widget.repository),
      ),
    );
    if (mounted && destination != null) {
      Navigator.pop<ReportSubmission>(context, (
        draft: _submitted!.draft,
        destination: destination,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (
      title,
      subtitle,
      action,
      callback,
      secondary,
      secondaryCallback,
    ) = switch (_step) {
      _ReportStep.issue => (
        'Create report',
        'Step 1 of 3 · Issue information',
        'Continue to location',
        _next,
        null,
        null,
      ),
      _ReportStep.location => (
        'Select location',
        'Step 2 of 3 · Where is the issue?',
        'Continue to details',
        _next,
        null,
        null,
      ),
      _ReportStep.details => (
        'Report details',
        'Step 3 of 3 · Description and photo',
        'Review report',
        _next,
        null,
        null,
      ),
      _ReportStep.review => (
        'Review your report',
        'Confirm the details before submitting',
        _saving ? 'Submitting…' : 'Submit report',
        _submit,
        'Edit details',
        () => _go(_ReportStep.details),
      ),
      _ReportStep.submitted => (
        'Report submitted',
        'Your report has been received',
        'View report',
        _viewReport,
        'Back to home',
        _back,
      ),
    };
    final content = switch (_step) {
      _ReportStep.issue => _issue(),
      _ReportStep.location => _locationFields(),
      _ReportStep.details => _description(),
      _ReportStep.review => _review(),
      _ReportStep.submitted => _receipt(),
    };
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: !_saving && _step == _ReportStep.issue,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: reporterHeader(title, subtitle, onBack: _saving ? null : _back),
        body: SafeArea(
          child: Form(
            key: _form,
            child: CustomScrollView(
              key: ValueKey(_step),
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      22,
                      16,
                      keyboard
                          ? 16
                          : secondary == null
                          ? 80
                          : 48,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...content,
                        if (_error case final error?) ...[
                          const SizedBox(height: 10),
                          Text(
                            error,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ],
                        SizedBox(height: keyboard ? 16 : 27),
                        const Spacer(),
                        FilledButton(
                          onPressed: _saving || _picking ? null : callback,
                          child: Text(action),
                        ),
                        if (secondary != null)
                          TextButton(
                            onPressed: _saving ? null : secondaryCallback,
                            child: Text(secondary),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _issue() => [
    const Text('What needs attention?', style: reporterTitle),
    const SizedBox(height: 30),
    _Field(
      'Issue category',
      DropdownButtonFormField<String>(
        key: ValueKey(_category),
        initialValue: _category,
        hint: const Text('Select a category'),
        isExpanded: true,
        items: [
          for (final category in reportCategories)
            DropdownMenuItem(value: category, child: Text(category)),
        ],
        onChanged: (category) => setState(() => _category = category),
        validator: _required,
      ),
    ),
    const SizedBox(height: 18),
    _Field(
      'Report title',
      TextFormField(
        controller: _title,
        decoration: const InputDecoration(
          hintText: 'Enter a short title',
          counterText: '',
        ),
        maxLength: 100,
        validator: _required,
      ),
    ),
    const SizedBox(height: 30),
    const Text('Choose the closest category', style: reporterCaption),
    const SizedBox(height: 10),
    Wrap(
      spacing: 8,
      children: [
        for (final (label, index) in [
          ('Electrical', 0),
          ('Plumbing', 1),
          ('Furniture', 3),
        ])
          ChoiceChip(
            label: Text(label),
            selected: _category == reportCategories[index],
            backgroundColor: reporterTint,
            labelStyle: const TextStyle(color: reporterPrimary, fontSize: 11),
            visualDensity: VisualDensity.compact,
            side: BorderSide.none,
            showCheckmark: false,
            onSelected: (_) =>
                setState(() => _category = reportCategories[index]),
          ),
      ],
    ),
    const SizedBox(height: 22),
    const ReporterCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Describe the issue clearly',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 12),
          Text(
            'Include what is damaged or not working. Avoid sharing personal information.',
            style: reporterCaption,
          ),
        ],
      ),
    ),
  ];

  List<Widget> _locationFields() => [
    const _Field(
      'Campus',
      InputDecorator(
        decoration: InputDecoration(),
        child: Text('TARUMT Main Campus'),
      ),
    ),
    const SizedBox(height: 16),
    _Field(
      'Block / venue',
      ReporterCard(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            Expanded(
              child: TextButton(
                onPressed: _chooseVenue,
                style: TextButton.styleFrom(alignment: Alignment.centerLeft),
                child: Text(
                  _venue?.name ?? 'Choose venue',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Choose on map',
              icon: const Icon(Icons.map_outlined),
              onPressed: _choosePin,
            ),
          ],
        ),
      ),
    ),
    if (_point != null && _venue == null) ...[
      const SizedBox(height: 16),
      _Field(
        'Venue or location name',
        TextFormField(
          controller: _customVenue,
          maxLength: 75,
          decoration: const InputDecoration(
            hintText: 'Name the selected location',
            counterText: '',
          ),
          validator: _required,
          onChanged: (_) => setState(() {}),
        ),
      ),
    ],
    const SizedBox(height: 16),
    _Field(
      'Floor',
      DropdownButtonFormField<String>(
        initialValue: _floor,
        isExpanded: true,
        hint: const Text('Choose floor (optional)'),
        items: [
          const DropdownMenuItem(value: null, child: Text('Unspecified')),
          for (final floor in [
            'Outside',
            'Basement',
            'Ground',
            for (var i = 1; i <= 20; i++) 'Level $i',
          ])
            DropdownMenuItem(value: floor, child: Text(floor)),
        ],
        onChanged: (value) => setState(() => _floor = value),
      ),
    ),
    const SizedBox(height: 16),
    _Field(
      'Room / area',
      TextFormField(
        controller: _room,
        maxLength: 45,
        decoration: const InputDecoration(
          hintText: 'Room or area (optional)',
          counterText: '',
        ),
        onChanged: (_) => setState(() {}),
      ),
    ),
    const SizedBox(height: 25),
    const Text('Check selected location', style: reporterTitle),
    const SizedBox(height: 12),
    ReporterCard(
      color: reporterTint,
      child: Row(
        spacing: 18,
        children: [
          const Icon(Icons.my_location, color: reporterPrimary),
          Expanded(
            child: Text(
              _location.isEmpty ? 'Choose where the issue occurred' : _location,
            ),
          ),
        ],
      ),
    ),
  ];

  List<Widget> _description() => [
    const Text('Tell us what happened', style: reporterTitle),
    const SizedBox(height: 24),
    _Field(
      'Description *',
      TextFormField(
        controller: _details,
        minLines: 6,
        maxLines: 9,
        maxLength: 2000,
        decoration: const InputDecoration(
          hintText: 'Describe the issue',
          counterText: '',
        ),
        validator: _required,
      ),
    ),
    const SizedBox(height: 24),
    const Text(
      'Attach photos (optional)',
      style: TextStyle(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 10),
    if (_photos.isNotEmpty) ...[
      ReportPhotoStrip(
        photos: _photos,
        onRemove: (index) => setState(() => _photos.removeAt(index)),
      ),
      const SizedBox(height: 12),
    ],
    if (_photos.length < 3)
      ReporterCard(
        color: reporterTint,
        onTap: _picking ? null : _addPhotos,
        child: SizedBox(
          width: double.infinity,
          child: Column(
            children: [
              const Icon(Icons.add, size: 34, color: reporterPrimary),
              Text(
                _picking ? 'Opening photos…' : 'Add photos',
                style: const TextStyle(
                  color: reporterPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'JPG or PNG · Up to 3 images · 1 MB each',
                style: reporterCaption,
              ),
            ],
          ),
        ),
      ),
    const SizedBox(height: 20),
    const Text(
      'Add enough detail for the maintenance team to understand the problem.',
      style: reporterCaption,
    ),
  ];

  List<Widget> _review() => [
    ReporterCard(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 360),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_title.text.trim(), style: reporterTitle),
            const SizedBox(height: 16),
            DecoratedBox(
              decoration: const ShapeDecoration(
                color: reporterTint,
                shape: StadiumBorder(),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  _category!,
                  style: const TextStyle(
                    color: reporterPrimary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const Divider(height: 32),
            Row(
              spacing: 12,
              children: [
                const Text('Location', style: reporterCaption),
                Expanded(
                  child: Text(
                    _location,
                    textAlign: TextAlign.end,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const Divider(height: 40),
            const Text('Description', style: reporterCaption),
            const SizedBox(height: 12),
            Text(_details.text.trim()),
            const Divider(height: 52),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Photos', style: reporterCaption),
                Text(
                  '${_photos.length} ${_photos.length == 1 ? 'attachment' : 'attachments'}',
                ),
              ],
            ),
            if (_photos.isNotEmpty) ...[
              const SizedBox(height: 10),
              ReportPhotoStrip(photos: _photos),
            ],
          ],
        ),
      ),
    ),
    const SizedBox(height: 22),
    Text(
      widget.repository.isDemo
          ? 'This demo report is saved on your device.'
          : 'Your report will be sent for campus administrator review.',
      style: reporterCaption,
    ),
  ];

  List<Widget> _receipt() => [
    const SizedBox(height: 45),
    const Center(child: ReportSuccessIcon()),
    const SizedBox(height: 28),
    const Text(
      'Thank you for reporting!',
      textAlign: TextAlign.center,
      style: reporterTitle,
    ),
    const SizedBox(height: 14),
    const Text(
      'Your report is now pending admin review. Track its progress in My reports.',
      textAlign: TextAlign.center,
      style: reporterCaption,
    ),
    const SizedBox(height: 48),
    ReporterCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('REPORT ID', style: reporterCaption),
                const SizedBox(height: 6),
                Text(reportReference(_id), style: reporterTitle),
              ],
            ),
          ),
          const StatusPill(ReportStatus.pending),
        ],
      ),
    ),
  ];
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.field);
  final String label;
  final Widget field;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(label, style: reporterCaption),
      field,
    ],
  );
}

class _VenuePicker extends StatefulWidget {
  const _VenuePicker({required this.venues});
  final List<CampusVenue> venues;

  @override
  State<_VenuePicker> createState() => _VenuePickerState();
}

class _VenuePickerState extends State<_VenuePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final venues = widget.venues
        .where((venue) => venue.name.toLowerCase().contains(_query))
        .toList();
    return Scaffold(
      appBar: reporterHeader(
        'Select venue',
        'TARUMT Main Campus',
        onBack: () => Navigator.maybePop(context),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
                decoration: const InputDecoration(
                  hintText: 'Search campus venues',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: venues.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final venue = venues[index];
                  return ReporterCard(
                    onTap: () => Navigator.pop(context, venue),
                    child: Row(
                      spacing: 12,
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: reporterPrimary,
                        ),
                        Expanded(child: Text(venue.name)),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                  );
                },
              ),
            ),
            if (venues.isEmpty) const Text('No matching venues'),
          ],
        ),
      ),
    );
  }
}
