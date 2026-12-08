import 'dart:convert';

import 'package:campus_care_app/reporter/models/campus_reports.dart';
import 'package:campus_care_app/reporter/services/reporter_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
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
