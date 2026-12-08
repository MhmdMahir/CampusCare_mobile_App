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

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const ReporterNetworkException();
    } on http.ClientException {
      throw const ReporterNetworkException();
    }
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
