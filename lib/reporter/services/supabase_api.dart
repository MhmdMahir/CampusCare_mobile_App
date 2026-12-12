import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../shared/data_management/remote_database.dart';
import 'reporter_errors.dart';

class SupabaseApi extends RemoteDatabase {
  SupabaseApi(super.url, super.key, {super.client});

  Future<http.Response> _send(http.Request request, String token) async {
    try {
      return await send(request, token: token);
    } on SyncFailure {
      throw const ReporterNetworkException();
    }
  }

  Future<void> uploadReportPhoto(
    String reference,
    List<int> bytes,
    String mimeType,
    String token,
  ) async {
    final request =
        http.Request(
            'POST',
            project.replace(path: '/storage/v1/object/$reference'),
          )
          ..followRedirects = false
          ..headers.addAll({'Content-Type': mimeType, 'x-upsert': 'false'})
          ..bodyBytes = bytes;
    final response = await _send(request, token);
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    Object? payload;
    try {
      payload = jsonDecode(response.body);
    } on FormatException {
      // Proxies can return non-JSON errors.
    }
    final details = payload is Map ? payload : const {};
    final code = [details['code'], details['error']]
        .whereType<String>()
        .where(
          (value) => RegExp(r'^[A-Za-z][A-Za-z0-9_]{0,63}$').hasMatch(value),
        )
        .firstOrNull;
    final status =
        int.tryParse('${details['statusCode']}') ?? response.statusCode;

    // A retry can encounter the same object after an interrupted report insert.
    if ((status == 400 || status == 409) &&
        (code == 'Duplicate' ||
            code == 'ResourceAlreadyExists' ||
            code == 'KeyAlreadyExists')) {
      return;
    }
    final reason = switch ((status, code)) {
      (_, 'NoSuchBucket' || 'BucketNotFound') =>
        'The report-photos bucket could not be found or accessed.',
      (401, _) => 'Your Storage session expired.',
      (403, _) || (_, 'AccessDenied' || 'Unauthorized') =>
        'Storage denied this account permission to upload.',
      (413, _) ||
      (_, 'EntityTooLarge') => 'The image exceeds the Storage upload limit.',
      (415, _) ||
      (_, 'InvalidMimeType') => 'The bucket rejected this image type.',
      (429, _) => 'Storage is rate limiting uploads. Try again shortly.',
      _ => 'The photo upload was rejected.',
    };
    final diagnostic = code == null ? 'HTTP $status' : 'HTTP $status, $code';
    throw ReporterApiException('$reason ($diagnostic)', status, code);
  }

  Future<String> readReportPhoto(String reference, String token) async {
    final request = http.Request(
      'GET',
      project.replace(path: '/storage/v1/object/authenticated/$reference'),
    )..followRedirects = false;
    final response = await _send(request, token);
    if (response.statusCode != 200) {
      throw ReporterApiException(
        'Could not load the private report photo.',
        response.statusCode,
        null,
      );
    }
    return base64Encode(response.bodyBytes);
  }

  Future<Object?> request(
    String path, {
    String? token,
    String? method,
    Map<String, String>? query,
    Map<String, Object?>? body,
    String? prefer,
    bool missingIsEmpty = false,
    String fallback = 'Could not complete the request. Try again.',
  }) async {
    try {
      return await sendJson(
        path,
        token: token,
        method: method,
        query: query,
        body: body,
        prefer: prefer,
        missingIsEmpty: missingIsEmpty,
        fallback: fallback,
      );
    } on RemoteRequestException catch (error) {
      final code = error.code;
      if (code == 'CC001') throw const LocationAssignmentException();
      if (code == 'CC002') throw const ReporterAccessRevoked();
      if (code == 'CC003') {
        fallback =
            'This report category is no longer available. Select another category.';
      }
      if (code == 'email_not_confirmed') {
        throw const ReporterException(
          'Confirm your campus email before signing in.',
        );
      }
      if (code == 'signup_disabled') {
        throw const ReporterException(
          'Registration is disabled. Contact your campus administrator.',
        );
      }
      if (error.status == 429) {
        fallback = 'Too many requests. Wait a moment and try again.';
      }
      throw ReporterApiException(fallback, error.status, code);
    } on SyncFailure {
      throw const ReporterNetworkException();
    }
  }
}
