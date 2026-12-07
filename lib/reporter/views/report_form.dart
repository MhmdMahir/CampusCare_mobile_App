import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

import '../models/campus_reports.dart';
import '../models/tarumt_campus.dart';
import '../services/reporter_repository.dart';
import '../view_models/report_form_view_model.dart';
import '../widgets/reporter_design.dart';
import 'assigned_location_fields.dart';
import 'campus_issue_map.dart';
import 'report_detail.dart';

typedef ReportSubmission = ({
  ReportDraft draft,
  ReportDetailAction? destination,
});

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
  late final ReportFormViewModel _model;
  ReportStep get _step => _model.step;
  bool get _saving => _model.saving;
  bool get _picking => _model.pickingPhotos;
  String? get _category => _model.category;
  String? get _error => _model.error;
  List<String> get _photos => _model.photos;
  CampusReport? get _submitted => _model.submitted;
  String? _floor;
  CampusVenue? _venue;
  LatLng? _point;

  void _onModelChanged() => setState(() {});

  @override
  void initState() {
    super.initState();
    _model = ReportFormViewModel(widget.repository)
      ..addListener(_onModelChanged);
    _venue = widget.initialVenue;
    _point = widget.initialPoint ?? _venue?.point;
  }

  @override
  void dispose() {
    _title.dispose();
    _details.dispose();
    _customVenue.dispose();
    _room.dispose();
    _model.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;

  String get _venueName => _venue?.name ?? _customVenue.text.trim();

  String get _location =>
      _model.location?.label ??
      [
        _venueName,
        ?_floor,
        if (_room.text.trim().isNotEmpty) _room.text.trim(),
      ].where((part) => part.isNotEmpty).join(' · ');

  void _go(ReportStep step) {
    FocusScope.of(context).unfocus();
    _model.go(step);
    if (step == ReportStep.location && !widget.repository.isDemo) {
      _model.loadLocations();
    }
  }

  void _back() {
    if (_saving) return;
    if (_step == ReportStep.issue || _step == ReportStep.submitted) {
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
      _go(ReportStep.values[_step.index - 1]);
    }
  }

  void _next() {
    if (!_form.currentState!.validate()) return;
    if (_step == ReportStep.location) {
      if (!widget.repository.isDemo && _model.location == null) {
        _model.showError(
          'Select a location assigned by your campus administrator.',
        );
        return;
      }
      if (widget.repository.isDemo &&
          (_point == null || !widget.campus.contains(_point!))) {
        _model.showError(
          'Select a venue or choose a location on the campus map.',
        );
        return;
      }
      if (_location.runes.length > 120) {
        _model.showError('Use a shorter location name or room description.');
        return;
      }
    }
    _go(ReportStep.values[_step.index + 1]);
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
      });
    }
  }

  Future<void> _submit() => _model.submit(
    title: _title.text,
    details: _details.text,
    venue: _location,
    point: _point,
  );

  Future<void> _viewReport() async {
    final destination = await Navigator.push<ReportDetailAction>(
      context,
      MaterialPageRoute(
        builder: (_) => ReportDetail(
          report: _submitted!,
          repository: widget.repository,
          hasCampusMap: widget.campus.contains(_submitted!.draft.point),
        ),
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
      ReportStep.issue => (
        'Create report',
        'Step 1 of 3 · Issue information',
        'Continue to location',
        _next,
        null,
        null,
      ),
      ReportStep.location => (
        'Select location',
        'Step 2 of 3 · Where is the issue?',
        'Continue to details',
        _next,
        null,
        null,
      ),
      ReportStep.details => (
        'Report details',
        'Step 3 of 3 · Description and photo',
        'Review report',
        _next,
        null,
        null,
      ),
      ReportStep.review => (
        'Review your report',
        'Confirm the details before submitting',
        _saving ? 'Submitting…' : 'Submit report',
        _submit,
        'Edit details',
        () => _go(ReportStep.details),
      ),
      ReportStep.submitted => (
        'Report submitted',
        'Your report has been received',
        'View report',
        _viewReport,
        'Back to home',
        _back,
      ),
    };
    final content = switch (_step) {
      ReportStep.issue => _issue(),
      ReportStep.location =>
        widget.repository.isDemo
            ? _locationFields()
            : [AssignedLocationFields(model: _model)],
      ReportStep.details => _description(),
      ReportStep.review => _review(),
      ReportStep.submitted => _receipt(),
    };
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;

    return PopScope(
      canPop: !_saving && _step == ReportStep.issue,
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
                          onPressed:
                              _saving ||
                                  _picking ||
                                  (_step == ReportStep.location &&
                                      !widget.repository.isDemo &&
                                      _model.location == null)
                              ? null
                              : callback,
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
    ReporterField(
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
        onChanged: _model.selectCategory,
        validator: _required,
      ),
    ),
    const SizedBox(height: 18),
    ReporterField(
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
            onSelected: (_) => _model.selectCategory(reportCategories[index]),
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
    const ReporterField(
      'Campus',
      InputDecorator(
        decoration: InputDecoration(),
        child: Text('TARUMT Main Campus'),
      ),
    ),
    const SizedBox(height: 16),
    ReporterField(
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
      ReporterField(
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
    ReporterField(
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
    ReporterField(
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
    ReporterField(
      'Description *',
      TextFormField(
        controller: _details,
        style: const TextStyle(fontSize: 14, height: 1.35),
        minLines: 7,
        maxLines: 9,
        maxLength: 2000,
        decoration: const InputDecoration(
          hintText: 'Describe the issue',
          counterText: '',
        ),
        validator: _required,
      ),
    ),
    const SizedBox(height: 34),
    const Text(
      'Attach photos (optional)',
      style: TextStyle(fontWeight: FontWeight.w600),
    ),
    const SizedBox(height: 10),
    if (_photos.isNotEmpty) ...[
      ReportPhotoStrip(
        photos: _photos,
        onRemove: _picking ? null : _model.removePhoto,
      ),
      const SizedBox(height: 12),
    ],
    if (_photos.length < 3)
      ReporterCard(
        color: reporterTint,
        onTap: _picking ? null : _model.addPhotos,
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
                Text(reportReference(_model.id), style: reporterTitle),
              ],
            ),
          ),
          const StatusPill(ReportStatus.pending),
        ],
      ),
    ),
  ];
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
