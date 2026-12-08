import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'reporter_errors.dart';

class SupabaseApi {
  SupabaseApi(String url, this._key, {http.Client? client})
    : project = Uri.parse(url),
      _client = client ?? http.Client() {
    if (project.scheme != 'https' ||
        project.host.isEmpty ||
        project.userInfo.isNotEmpty ||
        project.hasQuery ||
        project.hasFragment ||
        (project.path.isNotEmpty && project.path != '/') ||
        _key.isEmpty ||
        _key.startsWith('sb_secret_') ||
        !_isPublicKey(_key)) {
      throw const ReporterException(
        'Set a valid HTTPS Supabase URL and publishable key.',
      );
    }
  }

  final Uri project;
  final String _key;
  final http.Client _client;

  Future<http.Response> _send(http.Request request) async {
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ReporterNetworkException();
    } on http.ClientException {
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
          ..headers.addAll({
            'apikey': _key,
            'Authorization': 'Bearer $token',
            'Content-Type': mimeType,
            'x-upsert': 'false',
          })
          ..bodyBytes = bytes;
    final response = await _send(request);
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
    final request =
        http.Request(
            'GET',
            project.replace(
              path: '/storage/v1/object/authenticated/$reference',
            ),
          )
          ..followRedirects = false
          ..headers.addAll({'apikey': _key, 'Authorization': 'Bearer $token'});
    final response = await _send(request);
    if (response.statusCode != 200) {
      throw ReporterApiException(
        'Could not load the private report photo.',
        response.statusCode,
        null,
      );
    }
    return base64Encode(response.bodyBytes);
  }

  static bool _isPublicKey(String key) {
    final parts = key.split('.');
    if (parts.length != 3) return key.startsWith('sb_publishable_');
    try {
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))),
      );
      return claims is Map && claims['role'] == 'anon';
    } catch (_) {
      return false;
    }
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
    final request = http.Request(
      method ?? (body == null ? 'GET' : 'POST'),
      project.replace(path: path, queryParameters: query),
    );
    request.headers.addAll({
      'apikey': _key,
      'Content-Type': 'application/json',
      'Authorization': ?(token == null ? null : 'Bearer $token'),
      'Prefer': ?prefer,
    });
    if (body != null) request.body = jsonEncode(body);

    final response = await _send(request);
    if (missingIsEmpty && response.statusCode == 404) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      try {
        final json = jsonDecode(response.body) as Map;
        code = (json['error_code'] ?? json['code'])?.toString();
      } on FormatException {
        // A gateway can return a non-JSON error body.
      } on TypeError {
        // Unexpected error payloads use the caller's safe message.
      }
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
      if (response.statusCode == 429) {
        fallback = 'Too many requests. Wait a moment and try again.';
      }
      throw ReporterApiException(fallback, response.statusCode, code);
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }
}
