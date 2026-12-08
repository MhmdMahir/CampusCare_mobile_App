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
    this.directTables = false,
  }) : _api = SupabaseApi(projectUrl, publishableKey, client: client);

  final SupabaseApi _api;
  final bool normalized;
  final bool directTables;
  Uri get project => _api.project;
  late final auth = SupabaseReporterAuth(
    _api,
    normalized: normalized,
    directTables: directTables,
  );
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
  Future<List<AssignedLocation>> assignedLocations() async {
    if (directTables) {
      final rows = await _list(
        '/rest/v1/venues',
        query: {
          'select': 'venue_id,building,floor,room_code,latitude,longitude',
          'order': 'building,floor,room_code,venue_id',
        },
      );
      return rows.map(_catalogLocation).toList();
    }
    return (await _list(
      normalized
          ? '/rest/v1/rpc/cc_reporter_locations'
          : '/rest/v1/rpc/my_reporter_locations',
      fallback: 'Could not load assigned locations.',
    )).map(AssignedLocation.fromJson).toList();
  }

  Future<List<Map<String, dynamic>>> campusMaps() async => directTables
      ? const []
      : _list(
          normalized
              ? '/rest/v1/rpc/cc_reporter_campuses'
              : '/rest/v1/rpc/my_reporter_campuses',
          fallback: 'Could not load campus maps.',
        );

  Future<Map<String, String>> categories() async => directTables
      ? {
          for (final row in await _list(
            '/rest/v1/categories',
            query: {'select': 'category_id,name', 'order': 'name,category_id'},
          ))
            row['category_id'].toString(): row['name'] as String,
        }
      : normalized
      ? {
          for (final row in await _list('/rest/v1/rpc/cc_reporter_categories'))
            row['id'] as String: row['name'] as String,
        }
      : {for (final category in reportCategories) category: category};

  static const _reportSelect =
      'id,location_id,category,venue,latitude,longitude,title,details,status,created_at,'
      'report_updates(status,created_at,note),report_feedback(rating,comment,created_at)';

  @override
  Future<List<CampusReport>> reports() async {
    if (directTables) return _directReports();
    return (await _list(
      normalized
          ? '/rest/v1/rpc/cc_reporter_reports'
          : '/rest/v1/campus_reports',
      query: normalized
          ? const {}
          : {'select': _reportSelect, 'order': 'created_at.desc,id.desc'},
    )).map(CampusReport.fromJson).toList();
  }

  Future<CampusReport> report(String id) async {
    if (directTables) {
      final reports = await _directReports(id);
      if (reports.isEmpty) {
        throw const ReporterException(
          'The server has not returned the report yet.',
        );
      }
      return reports.single;
    }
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

  AssignedLocation _catalogLocation(Map<String, dynamic> row) =>
      AssignedLocation(
        id: row['venue_id'].toString(),
        campusId: 'venue-catalog',
        campus: 'Venue catalog',
        block: row['building'] as String,
        floor: row['floor']?.toString() ?? 'Unspecified floor',
        room: row['room_code']?.toString() ?? 'General area',
        point: reportCoordinates(row),
      );

  Future<List<CampusReport>> _directReports([String? id]) async {
    final owner = await _directOwner();
    final rows = await _list(
      '/rest/v1/reports',
      query: {
        'select':
            'report_id,category_id,venue_id,title,description,status,created_at,updated_at,rejection_reason,photo_url,categories(name),venues(venue_id,building,floor,room_code,latitude,longitude)',
        'reporter_id': 'eq.$owner',
        if (id != null) 'report_id': 'eq.$id',
        'order': 'created_at.desc,report_id.desc',
      },
    );
    return rows.map((row) {
      final venue = row['venues'] as Map<String, dynamic>?;
      final location = venue == null ? null : _catalogLocation(venue);
      final status = row['status'] == 'in_progress'
          ? 'inProgress'
          : row['status'];
      return CampusReport.fromJson({
        'id': row['report_id'],
        'category_id': row['category_id']?.toString(),
        'category':
            (row['categories'] as Map?)?['name'] ?? 'Category unavailable',
        'location_id': row['venue_id']?.toString(),
        'venue': location?.label ?? 'Venue unavailable',
        'latitude': location?.point?.latitude,
        'longitude': location?.point?.longitude,
        'title': row['title'],
        'details': row['description'] ?? '',
        'photo_url': row['photo_url'],
        'report_updates': [
          {
            'status': status,
            'created_at': row['updated_at'] ?? row['created_at'],
            'note': row['rejection_reason'],
          },
        ],
      });
    }).toList();
  }

  Future<Object> _directOwner() async {
    final current = session ?? (throw const ReporterSessionExpired());
    final profile = await auth.directProfile(
      current.reporter.id,
      current.accessToken,
    );
    if (!identical(session, current)) throw const ReporterSessionExpired();
    return profile['user_id'] as Object;
  }

  String get _token =>
      session?.accessToken ?? (throw const ReporterSessionExpired());

  @override
  Future<void> submit(ReportDraft draft) async {
    if (directTables) {
      final owner = await _directOwner();
      final current = session!;
      String? photoReference;
      if (draft.photos.isNotEmpty) {
        photoReference = await _uploadDirectPhoto(draft, current);
        if (!identical(session, current)) throw const ReporterSessionExpired();
      }
      await _api.request(
        '/rest/v1/reports',
        token: _token,
        query: {'on_conflict': 'report_id'},
        prefer: 'resolution=ignore-duplicates,return=minimal',
        body: {
          'report_id': draft.id,
          'reporter_id': owner,
          'category_id': draft.categoryId,
          'venue_id': draft.locationId,
          'title': draft.title,
          'description': draft.details,
          'status': 'pending',
          'photo_url': ?photoReference,
        },
        fallback:
            'Could not submit the report with your current database permissions.',
      );
      return;
    }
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

  // A report keeps its stable ID through sync retries and owns one private object.
  String _directPhotoPrefix(String authId, String reportId) =>
      'report-photos/$authId/$reportId';

  Future<String> _uploadDirectPhoto(
    ReportDraft draft,
    SupabaseReporterSession current,
  ) async {
    if (draft.photos.length != 1) {
      throw const ReporterException('Attach at most one report photo.');
    }
    final encoded = draft.photos.single;
    final isJpeg = encoded.startsWith('/9j/');
    if (!isJpeg && !encoded.startsWith('iVBORw0KGgo')) {
      throw const ReporterException('Choose a JPG or PNG photo.');
    }
    final bytes = base64Decode(encoded);
    if (bytes.length < 12 || bytes.length > 1048576) {
      throw const ReporterException('Choose a photo up to 1 MB.');
    }
    final prefix = _directPhotoPrefix(current.reporter.id, draft.id);
    final path = isJpeg ? '$prefix.jpg' : '$prefix.png';
    await _api.uploadReportPhoto(
      path,
      bytes,
      isJpeg ? 'image/jpeg' : 'image/png',
      current.accessToken,
    );
    return path;
  }

  @override
  Future<List<String>> photosFor(CampusReport report) async {
    if (report.draft.photos.isNotEmpty) return report.draft.photos;
    if (directTables) {
      final current = session ?? (throw const ReporterSessionExpired());
      final prefix = _directPhotoPrefix(current.reporter.id, report.draft.id);
      final path = report.draft.photoReference;
      if (path == null || (path != '$prefix.jpg' && path != '$prefix.png')) {
        return const [];
      }
      return [await _api.readReportPhoto(path, current.accessToken)];
    }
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
    if (directTables) {
      throw const ReporterException(
        'Feedback is unavailable for this database.',
      );
    }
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
