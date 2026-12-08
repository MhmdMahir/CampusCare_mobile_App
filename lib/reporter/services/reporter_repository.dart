import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/tarumt_campus.dart';

import 'reporter_errors.dart';
import 'supabase_api.dart';
import 'supabase_reporter_auth.dart';

export 'reporter_errors.dart';

abstract interface class ReporterAccountActions {
  Future<void> register(String email, String password);
  Future<void> requestPasswordReset(String email);
  Future<void> resetPassword(String email, String code, String password);
}

abstract interface class ReporterRepository {
  bool get isDemo;
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  });
  Future<List<CampusReport>> reports();
  Future<List<AssignedLocation>> assignedLocations();
  Future<void> submit(ReportDraft draft);
  Future<List<String>> photosFor(CampusReport report);
  Future<void> giveFeedback(String reportId, ResolutionFeedback feedback);
  void signOut();
}

class DemoReporterRepository implements ReporterRepository {
  DemoReporterRepository(this.campus, {this.directory});

  final TarumtCampus campus;
  final Future<Directory> Function()? directory;
  Reporter? _reporter;
  Future<void> _writes = Future.value();

  @override
  bool get isDemo => true;

  @override
  Future<List<AssignedLocation>> assignedLocations() async => const [];

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  }) async {
    final role = demoRole.name;
    return _reporter = (
      id: role,
      email: '$role@example.invalid',
      role: demoRole,
    );
  }

  @override
  void signOut() => _reporter = null;

  Future<File> _file(Reporter reporter) async {
    final documents = await (directory ?? getApplicationDocumentsDirectory)();
    return File('${documents.path}/campuscare-demo-${reporter.id}.json');
  }

  Future<List<CampusReport>> _read(File file, Reporter reporter) async {
    if (!await file.exists()) return _samples(reporter);
    final rows = jsonDecode(await file.readAsString()) as List;
    return rows
        .cast<Map<String, dynamic>>()
        .map(CampusReport.fromJson)
        .toList();
  }

  @override
  Future<List<CampusReport>> reports() async {
    final reporter = _reporter!;
    await _writes;
    return _read(await _file(reporter), reporter);
  }

  Future<void> _mutate(void Function(List<CampusReport>) change) {
    final reporter = _reporter!;
    final write = _writes.then((_) async {
      final file = await _file(reporter);
      final reports = await _read(file, reporter);
      change(reports);
      final temp = File('${file.path}.tmp');
      await temp.writeAsString(
        jsonEncode(reports.map((report) => report.toJson()).toList()),
        flush: true,
      );
      await temp.rename(file.path);
    });
    _writes = write.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return write;
  }

  @override
  Future<void> submit(ReportDraft draft) => _mutate((reports) {
    if (draft.point == null || !campus.contains(draft.point!)) {
      throw const ReporterException(
        'Choose a point inside the campus boundary.',
      );
    }
    if (reports.any((report) => report.draft.id == draft.id)) return;
    reports.insert(
      0,
      CampusReport(draft, [
        (status: ReportStatus.pending, date: DateTime.now(), note: null),
      ]),
    );
  });

  @override
  Future<List<String>> photosFor(CampusReport report) async =>
      report.draft.photos;

  @override
  Future<void> giveFeedback(String reportId, ResolutionFeedback feedback) =>
      _mutate((reports) {
        final index = reports.indexWhere(
          (report) => report.draft.id == reportId,
        );
        if (index == -1 || reports[index].status != ReportStatus.resolved) {
          throw const ReporterException(
            'Feedback is available for resolved reports.',
          );
        }
        final report = reports[index];
        if (report.feedback != null) return;
        reports[index] = CampusReport(
          report.draft,
          report.updates,
          feedback: feedback,
        );
      });

  List<CampusReport> _samples(Reporter reporter) {
    final now = DateTime.now();
    final samples = [
      ('way/545244087', 'Water fountain leaking', ReportStatus.pending, null),
      (
        'way/545244089',
        'Hall lighting has failed',
        ReportStatus.inProgress,
        'Assigned for inspection.',
      ),
      (
        'way/545244088',
        'Damaged handrail',
        ReportStatus.invalid,
        'This issue was already reported and is being tracked separately.',
      ),
      (
        'way/545244083',
        'Loose chair leg',
        ReportStatus.resolved,
        'The chair was repaired and checked.',
      ),
    ];
    return [
      for (final (index, (venueId, title, status, note)) in samples.indexed)
        if (campus.venue(venueId) case final venue?)
          CampusReport(
            ReportDraft(
              id: 'demo-${reporter.id}-$index',
              category: reportCategories[[1, 0, 5, 3][index]],
              venue: venue.name,
              point: venue.point,
              title: title,
              details: 'Sample facility report for ${venue.name}.',
            ),
            [
              (
                status: ReportStatus.pending,
                date: now.subtract(Duration(days: index + 1)),
                note: null,
              ),
              if (status == ReportStatus.resolved)
                (
                  status: ReportStatus.inProgress,
                  date: now.subtract(const Duration(days: 2)),
                  note: 'Assigned to maintenance.',
                ),
              if (status != ReportStatus.pending)
                (
                  status: status,
                  date: now.subtract(Duration(hours: index)),
                  note: note,
                ),
            ],
          ),
    ];
  }
}

class SharedReporterRepository
    implements ReporterRepository, ReporterAccountActions {
  SharedReporterRepository(
    String projectUrl,
    String publishableKey, {
    http.Client? client,
    this.normalized = false,
  }) : _api = SupabaseApi(projectUrl, publishableKey, client: client);

  final SupabaseApi _api;
  final bool normalized;
  Uri get project => _api.project;
  late final auth = SupabaseReporterAuth(_api, normalized: normalized);
  SupabaseReporterSession? session;

  @override
  bool get isDemo => false;

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  }) async {
    session = await auth.signIn(email, password);
    return session!.reporter;
  }

  @override
  void signOut() => session = null;

  Future<List<Map<String, dynamic>>> _list(
    String path, {
    Map<String, String> query = const {},
    String fallback = 'Could not load data from Supabase.',
  }) async {
    const size = 100;
    final token = session?.accessToken;
    if (token == null) throw const ReporterSessionExpired();
    final result = <Map<String, dynamic>>[];
    for (var offset = 0; ; offset += size) {
      if (session?.accessToken != token) throw const ReporterSessionExpired();
      final page =
          await _api.request(
                path,
                token: token,
                query: {...query, 'limit': '$size', 'offset': '$offset'},
                fallback: fallback,
              )
              as List;
      result.addAll(page.cast<Map<String, dynamic>>());
      if (page.length < size) return result;
    }
  }

  @override
  Future<List<AssignedLocation>> assignedLocations() async => (await _list(
    normalized
        ? '/rest/v1/rpc/cc_reporter_locations'
        : '/rest/v1/rpc/my_reporter_locations',
    fallback: 'Could not load assigned locations.',
  )).map(AssignedLocation.fromJson).toList();

  Future<List<Map<String, dynamic>>> campusMaps() => _list(
    normalized
        ? '/rest/v1/rpc/cc_reporter_campuses'
        : '/rest/v1/rpc/my_reporter_campuses',
    fallback: 'Could not load campus maps.',
  );

  Future<Map<String, String>> categories() async => normalized
      ? {
          for (final row in await _list('/rest/v1/rpc/cc_reporter_categories'))
            row['id'] as String: row['name'] as String,
        }
      : {for (final category in reportCategories) category: category};

  static const _reportSelect =
      'id,location_id,category,venue,latitude,longitude,title,details,status,created_at,'
      'report_updates(status,created_at,note),report_feedback(rating,comment,created_at)';

  @override
  Future<List<CampusReport>> reports() async => (await _list(
    normalized ? '/rest/v1/rpc/cc_reporter_reports' : '/rest/v1/campus_reports',
    query: normalized
        ? const {}
        : {'select': _reportSelect, 'order': 'created_at.desc,id.desc'},
  )).map(CampusReport.fromJson).toList();

  Future<CampusReport> report(String id) async {
    final rows = await _list(
      normalized
          ? '/rest/v1/rpc/cc_reporter_reports'
          : '/rest/v1/campus_reports',
      query: normalized
          ? {'target': id}
          : {'select': _reportSelect, 'id': 'eq.$id'},
    );
    if (rows.isEmpty) {
      throw const ReporterException(
        'The server has not returned the report yet.',
      );
    }
    return CampusReport.fromJson(rows.single);
  }

  String get _token =>
      session?.accessToken ?? (throw const ReporterSessionExpired());

  @override
  Future<void> submit(ReportDraft draft) async {
    await _api.request(
      normalized
          ? '/rest/v1/rpc/cc_submit_report'
          : draft.photos.isEmpty
          ? '/rest/v1/rpc/submit_campus_report'
          : '/rest/v1/rpc/submit_campus_report_with_photos',
      token: _token,
      body: {
        'report': {
          'id': draft.id,
          'location_id': draft.locationId,
          if (normalized)
            'category_id': draft.categoryId
          else
            'category': draft.category,
          'title': draft.title,
          'details': draft.details,
          if (draft.photos.isNotEmpty) 'photos': draft.photos,
        },
      },
      fallback:
          'Could not submit the report. Check that the location is available.',
    );
  }

  @override
  Future<List<String>> photosFor(CampusReport report) async {
    if (report.draft.photos.isNotEmpty) return report.draft.photos;
    final rows =
        await _api.request(
              normalized
                  ? '/rest/v1/rpc/cc_reporter_photos'
                  : '/rest/v1/report_photos',
              token: _token,
              query: normalized
                  ? {'target': report.draft.id}
                  : {
                      'select': 'data',
                      'report_id': 'eq.${report.draft.id}',
                      'order': 'position',
                    },
            )
            as List;
    return rows.map((row) => row['data'] as String).toList();
  }

  @override
  Future<void> register(String email, String password) =>
      auth.register(email, password);

  @override
  Future<void> requestPasswordReset(String email) =>
      auth.requestPasswordReset(email);

  @override
  Future<void> resetPassword(String email, String code, String password) =>
      auth.resetPassword(email, code, password);

  @override
  Future<void> giveFeedback(
    String reportId,
    ResolutionFeedback feedback,
  ) async {
    await _api.request(
      normalized
          ? '/rest/v1/rpc/cc_submit_feedback'
          : '/rest/v1/report_feedback',
      token: _token,
      query: normalized ? null : {'on_conflict': 'report_id'},
      prefer: normalized ? null : 'resolution=ignore-duplicates,return=minimal',
      body: normalized
          ? {
              'target': reportId,
              'stars': feedback.rating,
              'message': feedback.comment,
            }
          : {
              'report_id': reportId,
              'reporter_id': session!.reporter.id,
              'rating': feedback.rating,
              'comment': feedback.comment,
            },
      fallback:
          'Could not send feedback. Only the owner of a resolved report can submit it.',
    );
  }
}
