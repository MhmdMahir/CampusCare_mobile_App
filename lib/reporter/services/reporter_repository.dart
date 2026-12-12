import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../shared/data_management/remote_database.dart';
import '../models/assigned_location.dart';
import '../models/campus_reports.dart';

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
  Future<Reporter> signIn({String email = '', String password = ''});
  Future<List<CampusReport>> reports();
  Future<List<AssignedLocation>> assignedLocations();
  Future<void> submit(ReportDraft draft);
  Future<List<String>> photosFor(CampusReport report);
  Future<void> giveFeedback(String reportId, ResolutionFeedback feedback);
  void signOut();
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
  RemoteDatabase get remote => _api;
  late final auth = SupabaseReporterAuth(
    _api,
    normalized: normalized,
    directTables: directTables,
  );
  SupabaseReporterSession? session;

  @override
  Future<Reporter> signIn({String email = '', String password = ''}) async {
    session = await auth.signIn(email, password);
    return session!.reporter;
  }

  @override
  void signOut() => session = null;

  Future<List<Map<String, dynamic>>> _list(
    String path, {
    Map<String, String> query = const {},
    String? requestToken,
    String fallback = 'Could not load data from Supabase.',
  }) async {
    const size = 100;
    final token = requestToken ?? session?.accessToken;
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

  Future<CampusReport> report(String id) async =>
      await findReport(id) ??
      (throw const ReporterException(
        'The server has not returned the report yet.',
      ));

  Future<CampusReport?> findReport(String id) async {
    if (directTables) return (await _directReports(id)).singleOrNull;
    final rows = await _list(
      normalized
          ? '/rest/v1/rpc/cc_reporter_reports'
          : '/rest/v1/campus_reports',
      query: normalized
          ? {'target': id}
          : {'select': _reportSelect, 'id': 'eq.$id'},
    );
    return rows.isEmpty ? null : CampusReport.fromJson(rows.single);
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
    final current = session ?? (throw const ReporterSessionExpired());
    final owner = await _directOwner(current);
    final rows = await _list(
      '/rest/v1/reports',
      requestToken: current.accessToken,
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

  Future<Object> _directOwner(SupabaseReporterSession current) async {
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
      final current = session ?? (throw const ReporterSessionExpired());
      final owner = await _directOwner(current);
      if (!identical(session, current)) throw const ReporterSessionExpired();
      String? photoReference;
      if (draft.photos.isNotEmpty) {
        photoReference = await _uploadDirectPhoto(draft, current);
        if (!identical(session, current)) throw const ReporterSessionExpired();
      }
      await _api.request(
        '/rest/v1/reports',
        token: current.accessToken,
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
