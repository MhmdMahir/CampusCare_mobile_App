import 'dart:convert';

import 'package:campus_care_app/campus_reports.dart';
import 'package:campus_care_app/reporter_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';

void main() {
  test('Shared mode signs in and uses the reporter API contracts', () async {
    const draft = ReportDraft(
      id: 'report-id',
      category: 'Electrical and lighting',
      venue: 'Library',
      point: LatLng(3.217, 101.731),
      title: 'Light is out',
      details: 'Ground floor entrance',
    );
    final requests = <String>[];
    final client = MockClient((request) async {
      final path = request.url.path;
      requests.add(path);
      expect(request.headers['apikey'], 'publishable-key');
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
      'publishable-key',
      client: client,
    );
    final session = await repository.signIn(
      email: 'staff@example.invalid',
      password: 'example',
    );
    expect(session.role, ReporterRole.staff);
    await repository.submit(draft);
    final report = (await repository.reports()).single;
    expect(report.status, ReportStatus.resolved);
    expect(report.updates.last.note, 'Repaired');
    expect(report.feedback?.rating, 5);
    expect(requests, [
      '/auth/v1/token',
      '/rest/v1/reporter_profiles',
      '/rest/v1/rpc/submit_campus_report',
      '/rest/v1/campus_reports',
    ]);
  });
}

http.Response _submit(http.Request request, ReportDraft draft) {
  expect(jsonDecode(request.body), {'report': draft.toJson()});
  return http.Response('', 204);
}
