import 'dart:convert';

import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
import 'package:campus_care_app/reporter/services/supabase_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('Storage policy rejection retains the useful status and code', () async {
    final client = MockClient(
      (_) async => http.Response(
        '{"statusCode":"403","error":"AccessDenied","message":"details"}',
        400,
      ),
    );
    addTearDown(client.close);
    final api = SupabaseApi(
      'https://example.invalid',
      'sb_publishable_test',
      client: client,
    );
    await expectLater(
      api.uploadReportPhoto(
        'report-photos/user/test.png',
        [1, 2, 3],
        'image/png',
        'test-token',
      ),
      throwsA(
        isA<ReporterApiException>()
            .having((error) => error.status, 'status', 403)
            .having(
              (error) => error.message,
              'message',
              contains('HTTP 403, AccessDenied'),
            ),
      ),
    );
  });

  test(
    'Direct table mode uses the Auth-linked profile and live venue catalog',
    () async {
      const photo =
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVQIHWP4DwABAgEAHZsowQAAAABJRU5ErkJggg==';
      const reference = 'report-photos/auth-user/report-id.png';
      var uploads = 0;
      final posts = <Map<String, dynamic>>[];
      final client = MockClient((request) async {
        final query = request.url.queryParameters;
        Object body;
        switch (request.url.path) {
          case '/auth/v1/token':
            body = {
              'access_token': 'user-token',
              'user': {'id': 'auth-user'},
            };
          case '/rest/v1/users':
            expect(query['auth_id'], 'eq.auth-user');
            expect(request.headers['authorization'], 'Bearer user-token');
            body = [
              {'user_id': '2414240', 'role': 'student', 'is_active': true},
            ];
          case '/rest/v1/venues':
            body = [
              {
                'venue_id': 'venue-id',
                'building': 'Block A',
                'floor': '1',
                'room_code': 'A102',
              },
            ];
          case '/rest/v1/categories':
            body = [
              {'category_id': 'category-id', 'name': 'Furniture'},
            ];
          case '/storage/v1/object/$reference':
            expect(request.method, 'POST');
            expect(request.headers['authorization'], 'Bearer user-token');
            expect(request.headers['content-type'], 'image/png');
            expect(request.headers['x-upsert'], 'false');
            expect(request.bodyBytes, base64Decode(photo));
            uploads++;
            return uploads == 1
                ? http.Response('{}', 200)
                : http.Response('{"error":"Duplicate"}', 400);
          case '/storage/v1/object/authenticated/$reference':
            expect(request.method, 'GET');
            expect(request.headers['authorization'], 'Bearer user-token');
            return http.Response.bytes(base64Decode(photo), 200);
          case '/rest/v1/reports':
            if (request.method == 'POST') {
              expect(query['on_conflict'], 'report_id');
              expect(
                request.headers['prefer'],
                contains('resolution=ignore-duplicates'),
              );
              posts.add(jsonDecode(request.body) as Map<String, dynamic>);
              return http.Response('', 204);
            }
            expect(query['reporter_id'], 'eq.2414240');
            expect(query['report_id'], 'eq.report-id');
            body = [
              {
                'report_id': 'report-id',
                'venue_id': 'venue-id',
                'category_id': 'category-id',
                'title': 'Broken chair',
                'description': 'Loose leg',
                'photo_url': reference,
                'status': 'in_progress',
                'created_at': '2026-12-08T00:00:00Z',
                'categories': {'name': 'Furniture'},
                'venues': {
                  'venue_id': 'venue-id',
                  'building': 'Block A',
                  'floor': '1',
                  'room_code': 'A102',
                },
              },
            ];
          default:
            fail('Unexpected request ${request.url.path}');
        }
        return http.Response(jsonEncode(body), 200);
      });
      addTearDown(client.close);
      final repo = SharedReporterRepository(
        'https://example.invalid',
        'sb_publishable_test',
        client: client,
        normalized: true,
        directTables: true,
      );
      expect(
        (await repo.signIn(
          email: 'student@example.invalid',
          password: 'test',
        )).id,
        'auth-user',
      );
      final venue = (await repo.assignedLocations()).single;
      expect(venue.point, isNull);
      expect(await repo.campusMaps(), isEmpty);
      expect(await repo.categories(), {'category-id': 'Furniture'});
      final draft = ReportDraft(
        id: 'report-id',
        category: 'Furniture',
        categoryId: 'category-id',
        venue: venue.label,
        locationId: venue.id,
        point: venue.point,
        title: 'Broken chair',
        details: 'Loose leg',
        photos: [photo],
      );
      await repo.submit(draft);
      await repo.submit(draft);
      expect(uploads, 2);
      expect(posts, hasLength(2));
      expect(posts.first, posts.last);
      expect(posts.first, {
        'report_id': 'report-id',
        'reporter_id': '2414240',
        'venue_id': 'venue-id',
        'category_id': 'category-id',
        'title': 'Broken chair',
        'description': 'Loose leg',
        'status': 'pending',
        'photo_url': reference,
      });
      final report = await repo.report('report-id');
      expect(report.status, ReportStatus.inProgress);
      expect(report.draft.venue, contains('A102'));
      expect(report.draft.point, isNull);
      expect(await repo.photosFor(report), [photo]);
    },
  );

  test('Shared mode signs in and uses the reporter API contracts', () async {
    const draft = ReportDraft(
      id: 'report-id',
      category: 'Electrical and lighting',
      venue: 'Block D · Level 2 · D201 · TARUMT Main Campus',
      locationId: 'location-id',
      point: LatLng(3.217, 101.731),
      title: 'Light is out',
      details: 'Ground floor entrance',
    );
    final requests = <String>[];
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(path);
      expect(request.headers['apikey'], 'sb_publishable_test');
      if (path != '/auth/v1/token') {
        expect(request.headers['authorization'], 'Bearer user-token');
      }

      return switch (path) {
        '/auth/v1/token' => http.Response(
          jsonEncode({
            'access_token': 'user-token',
            'user': {'id': 'staff-id', 'email': 'staff@example.invalid'},
          }),
          200,
        ),
        '/rest/v1/reporter_profiles' => http.Response(
          '[{"role":"staff"}]',
          200,
        ),
        '/rest/v1/rpc/my_reporter_locations' => http.Response(
          jsonEncode([
            {
              'id': 'location-id',
              'campus_id': 'campus-id',
              'campus': 'TARUMT Main Campus',
              'block': 'Block D',
              'floor': 'Level 2',
              'room': 'D201',
              'latitude': 3.217,
              'longitude': 101.731,
            },
          ]),
          200,
        ),
        '/rest/v1/rpc/submit_campus_report' => _submit(request, draft),
        '/rest/v1/campus_reports' => http.Response(
          jsonEncode([
            {
              ...draft.toJson(),
              'report_updates': [
                {
                  'status': 'resolved',
                  'created_at': '2026-11-23T02:00:00Z',
                  'note': 'Repaired',
                },
                {
                  'status': 'pending',
                  'created_at': '2026-11-23T00:00:00Z',
                  'note': null,
                },
              ],
              'report_feedback': {'rating': 5, 'comment': 'Thanks'},
            },
          ]),
          200,
        ),
        _ => throw StateError('Unexpected endpoint: $path'),
      };
    });
    addTearDown(client.close);

    final repository = SharedReporterRepository(
      'https://campus.example.invalid',
      'sb_publishable_test',
      client: client,
    );
    final session = await repository.signIn(
      email: 'staff@example.invalid',
      password: 'example',
    );
    expect(session.role, ReporterRole.staff);
    final location = (await repository.assignedLocations()).single;
    expect(location.point!.latitude, draft.point!.latitude);
    expect(location.label, draft.venue);
    await repository.submit(draft);
    final report = (await repository.reports()).single;
    expect(report.status, ReportStatus.resolved);
    expect(report.updates.last.note, 'Repaired');
    expect(report.feedback?.rating, 5);
    expect(requests, [
      '/auth/v1/token',
      '/rest/v1/reporter_profiles',
      '/rest/v1/rpc/my_reporter_locations',
      '/rest/v1/rpc/submit_campus_report',
      '/rest/v1/campus_reports',
    ]);
  });

  test(
    'Shared recovery exchanges the emailed code for a password update',
    () async {
      final methods = <String>[];
      final client = MockClient((request) async {
        methods.add(request.method);
        final body = jsonDecode(request.body) as Map;
        switch (request.url.path) {
          case '/auth/v1/recover':
            expect(body, {'email': 'student@example.invalid'});
            return http.Response('{}', 200);
          case '/auth/v1/verify':
            expect(body, {
              'email': 'student@example.invalid',
              'token': '123456',
              'type': 'recovery',
            });
            return http.Response('{"access_token":"reset-token"}', 200);
          case '/auth/v1/user':
            expect(request.headers['authorization'], 'Bearer reset-token');
            expect(body, {'password': 'new-password'});
            return http.Response('{}', 200);
        }
        throw StateError('Unexpected endpoint: ${request.url.path}');
      });
      addTearDown(client.close);
      final repository = SharedReporterRepository(
        'https://campus.example.invalid',
        'sb_publishable_test',
        client: client,
      );
      await repository.requestPasswordReset('student@example.invalid');
      await repository.resetPassword(
        'student@example.invalid',
        '123456',
        'new-password',
      );
      expect(methods, ['POST', 'POST', 'PUT']);
    },
  );
}

http.Response _submit(http.Request request, ReportDraft draft) {
  expect(jsonDecode(request.body), {
    'report': {
      'id': draft.id,
      'location_id': draft.locationId,
      'category': draft.category,
      'title': draft.title,
      'details': draft.details,
    },
  });
  return http.Response('', 204);
}
