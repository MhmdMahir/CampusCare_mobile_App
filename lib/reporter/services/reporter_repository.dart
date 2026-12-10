import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../models/assigned_location.dart';
import '../models/campus_reports.dart';
import '../models/tarumt_campus.dart';

class ReporterException implements Exception {
  const ReporterException(this.message);
  final String message;
}

class LocationAssignmentException extends ReporterException {
  const LocationAssignmentException()
    : super(
        'This location is no longer assigned to you. Choose from the updated list.',
      );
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
    if (!campus.contains(draft.point)) {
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

class SharedReporterRepository implements ReporterRepository {
  SharedReporterRepository(
    String projectUrl,
    this.publishableKey, {
    http.Client? client,
  }) : projectUrl = Uri.parse(projectUrl),
       _client = client ?? http.Client() {
    if (this.projectUrl.scheme != 'https' ||
        this.projectUrl.host.isEmpty ||
        publishableKey.isEmpty) {
      throw const ReporterException(
        'Set a valid HTTPS Supabase URL and publishable key.',
      );
    }
  }

  final Uri projectUrl;
  final String publishableKey;
  final http.Client _client;
  String? _accessToken;
  String? _reporterId;

  @override
  bool get isDemo => false;

  @override
  Future<Reporter> signIn({
    String email = '',
    String password = '',
    ReporterRole demoRole = ReporterRole.student,
  }) async {
    final data =
        await _request(
              '/auth/v1/token',
              query: {'grant_type': 'password'},
              body: {'email': email, 'password': password},
              fallback:
                  'Sign-in failed. Check your issued account and password.',
            )
            as Map<String, dynamic>;
    _accessToken = data['access_token'] as String;
    final user = data['user'] as Map<String, dynamic>;
    final id = user['id'] as String;
    try {
      final profiles =
          await _request(
                '/rest/v1/reporter_profiles',
                query: {'select': 'role', 'id': 'eq.$id'},
              )
              as List;
      if (profiles.isEmpty) {
        throw const ReporterException(
          'Ask the campus administrator to enable your reporter account.',
        );
      }
      final role = ReporterRole.values.byName(
        profiles.single['role'] as String,
      );
      _reporterId = id;
      return (id: id, email: user['email'] as String? ?? email, role: role);
    } catch (_) {
      signOut();
      rethrow;
    }
  }

  @override
  void signOut() {
    _accessToken = null;
    _reporterId = null;
  }

  @override
  Future<List<AssignedLocation>> assignedLocations() async {
    final rows =
        await _request(
              '/rest/v1/rpc/my_reporter_locations',
              fallback: 'Could not load assigned locations. Try again.',
            )
            as List;
    return rows
        .cast<Map<String, dynamic>>()
        .map(AssignedLocation.fromJson)
        .toList();
  }

  @override
  Future<List<CampusReport>> reports() async {
    final rows =
        await _request(
              '/rest/v1/campus_reports',
              query: {
                'select':
                    'id,location_id,category,venue,latitude,longitude,title,details,report_updates(status,created_at,note),report_feedback(rating,comment)',
                'order': 'created_at.desc,id.desc',
              },
            )
            as List;
    return rows
        .cast<Map<String, dynamic>>()
        .map(CampusReport.fromJson)
        .toList();
  }

  @override
  Future<void> submit(ReportDraft draft) async {
    await _request(
      draft.photos.isEmpty
          ? '/rest/v1/rpc/submit_campus_report'
          : '/rest/v1/rpc/submit_campus_report_with_photos',
      body: {
        'report': {
          'id': draft.id,
          'location_id': draft.locationId,
          'category': draft.category,
          'title': draft.title,
          'details': draft.details,
          if (draft.photos.isNotEmpty) 'photos': draft.photos,
        },
      },
      fallback: draft.photos.isEmpty
          ? 'Could not submit the report. Try again.'
          : 'Could not submit photos. Check your connection and that the shared server has the photo migration.',
    );
  }

  @override
  Future<List<String>> photosFor(CampusReport report) async {
    if (report.draft.photos.isNotEmpty) return report.draft.photos;
    final rows =
        await _request(
              '/rest/v1/report_photos',
              query: {
                'select': 'data',
                'report_id': 'eq.${report.draft.id}',
                'order': 'position',
              },
              missingIsEmpty: true,
            )
            as List?;
    return rows?.map((row) => row['data'] as String).toList() ?? const [];
  }

  Future<void> requestPasswordReset(String email) async {
    await _request('/auth/v1/recover', body: {'email': email});
  }

  Future<void> resetPassword(String email, String code, String password) async {
    final result =
        await _request(
              '/auth/v1/verify',
              body: {'email': email, 'token': code, 'type': 'recovery'},
              fallback:
                  'That code was invalid or has expired. Request a new code.',
            )
            as Map<String, dynamic>;
    await _request(
      '/auth/v1/user',
      body: {'password': password},
      recoveryToken: result['access_token'] as String,
      fallback:
          'Could not change the password. Check the password requirements and request a new code.',
    );
  }

  @override
  Future<void> giveFeedback(
    String reportId,
    ResolutionFeedback feedback,
  ) async {
    await _request(
      '/rest/v1/report_feedback',
      query: {'on_conflict': 'report_id'},
      prefer: 'resolution=ignore-duplicates,return=minimal',
      body: {
        'report_id': reportId,
        'reporter_id': _reporterId,
        'rating': feedback.rating,
        'comment': feedback.comment,
      },
    );
  }

  Future<Object?> _request(
    String path, {
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? prefer,
    String? recoveryToken,
    bool missingIsEmpty = false,
    String fallback = 'Could not complete the request. Try again.',
  }) async {
    final url = projectUrl.replace(path: path, queryParameters: query);
    final headers = {
      'apikey': publishableKey,
      'Content-Type': 'application/json',
      if ((recoveryToken ?? _accessToken) case final token?)
        'Authorization': 'Bearer $token',
      'Prefer': ?prefer,
    };
    final response =
        await (body == null
                ? _client.get(url, headers: headers)
                : recoveryToken != null
                ? _client.put(url, headers: headers, body: jsonEncode(body))
                : _client.post(url, headers: headers, body: jsonEncode(body)))
            .timeout(const Duration(seconds: 20));
    if (missingIsEmpty && response.statusCode == 404) return null;
    if (response.statusCode == 401 && _accessToken != null) {
      throw const ReporterException(
        'Your session expired. Sign out and sign in again.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (path.startsWith('/rest/v1/rpc/submit_campus_report') &&
          response.body.contains('"CC001"')) {
        throw const LocationAssignmentException();
      }
      throw ReporterException(fallback);
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }
}
