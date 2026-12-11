import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'local_database.dart';

enum SyncFailureKind { temporary, rejected, conflict, expired }

class SyncFailure implements Exception {
  const SyncFailure(this.kind, this.message);

  final SyncFailureKind kind;
  final String message;
}

class RemoteRequestException extends SyncFailure {
  RemoteRequestException(String message, this.status, this.code)
    : super(switch (status) {
        401 => SyncFailureKind.expired,
        408 || 425 || 429 => SyncFailureKind.temporary,
        >= 500 => SyncFailureKind.temporary,
        _ => SyncFailureKind.rejected,
      }, message);

  final int status;
  final String? code;
}

class RemoteDatabase {
  RemoteDatabase(String url, this._key, {http.Client? client})
    : project = Uri.parse(url),
      _client = client ?? http.Client() {
    if (project.scheme != 'https' ||
        project.host.isEmpty ||
        project.userInfo.isNotEmpty ||
        project.hasQuery ||
        project.hasFragment ||
        (project.path.isNotEmpty && project.path != '/') ||
        !_isPublicKey(_key)) {
      throw ArgumentError(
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

  Future<http.Response> send(http.Request request, {String? token}) async {
    request.followRedirects = false;
    request.headers['apikey'] = _key;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    try {
      return await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw const SyncFailure(
        SyncFailureKind.temporary,
        'Supabase did not respond in time. Try again.',
      );
    } on http.ClientException {
      throw const SyncFailure(
        SyncFailureKind.temporary,
        'Could not reach Supabase. Check your connection and try again.',
      );
    }
  }

  Future<Object?> sendJson(
    String path, {
    String? token,
    String? method,
    Map<String, String>? query,
    OfflineData? body,
    String? prefer,
    bool missingIsEmpty = false,
    String fallback = 'Could not complete the request. Try again.',
  }) async {
    final request = http.Request(
      method ?? (body == null ? 'GET' : 'POST'),
      project.replace(path: path, queryParameters: query),
    );
    request.headers.addAll({
      'Content-Type': 'application/json',
      'Prefer': ?prefer,
    });
    if (body != null) request.body = jsonEncode(body);
    final response = await send(request, token: token);
    if (missingIsEmpty && response.statusCode == 404) return null;
    if (response.statusCode < 200 || response.statusCode >= 300) {
      String? code;
      try {
        final data = jsonDecode(response.body);
        if (data is Map) {
          code = (data['error_code'] ?? data['code'])?.toString();
        }
      } on FormatException {
        // Gateways can return a non-JSON error body.
      }
      final message = switch (response.statusCode) {
        401 => 'Your session expired. Sign in again.',
        403 => 'Your account no longer has permission for this change.',
        429 => 'Too many requests. Wait a moment and try again.',
        _ => fallback,
      };
      throw RemoteRequestException(message, response.statusCode, code);
    }
    return response.body.isEmpty ? null : jsonDecode(response.body);
  }

  Future<List<OfflineData>> fetch(
    String table, {
    required String token,
    required Set<String> columns,
    Map<String, Object> equals = const {},
    String? orderBy,
    Object? after,
    int limit = 100,
    int? offset,
  }) async {
    if (limit < 1 || (offset != null && offset < 0)) {
      throw ArgumentError('Invalid page.');
    }
    if (after != null && (orderBy == null || equals.containsKey(orderBy))) {
      throw ArgumentError('A cursor requires a distinct ordering column.');
    }
    return _list(
      await sendJson(
        _table(table),
        token: token,
        query: {
          ..._filters(equals),
          'select': _select(columns),
          if (orderBy != null) 'order': '${checkedIdentifier(orderBy)}.asc',
          if (after != null) orderBy!: 'gt.$after',
          'limit': '$limit',
          if (offset != null) 'offset': '$offset',
        },
      ),
    );
  }

  Future<List<OfflineData>> insert(
    String table,
    OfflineData data, {
    required String token,
    required Set<String> returning,
    String? ignoreConflictOn,
  }) => _write(
    table,
    'POST',
    token,
    returning,
    data: data,
    conflictOn: ignoreConflictOn,
    resolution: 'ignore-duplicates',
  );

  Future<List<OfflineData>> upsert(
    String table,
    OfflineData data, {
    required String token,
    required Set<String> returning,
    required String conflictOn,
  }) => _write(
    table,
    'POST',
    token,
    returning,
    data: data,
    conflictOn: conflictOn,
    resolution: 'merge-duplicates',
  );

  Future<List<OfflineData>> update(
    String table,
    OfflineData data, {
    required String token,
    required Set<String> returning,
    required Map<String, Object> equals,
  }) => _write(table, 'PATCH', token, returning, data: data, equals: equals);

  Future<List<OfflineData>> delete(
    String table, {
    required String token,
    required Set<String> returning,
    required Map<String, Object> equals,
  }) => _write(table, 'DELETE', token, returning, equals: equals);

  Future<Object?> rpc(
    String function,
    OfflineData arguments, {
    required String token,
  }) => sendJson(
    '/rest/v1/rpc/${checkedIdentifier(function)}',
    token: token,
    body: arguments,
  );

  Future<List<OfflineData>> _write(
    String table,
    String method,
    String token,
    Set<String> columns, {
    OfflineData? data,
    String? conflictOn,
    String? resolution,
    Map<String, Object> equals = const {},
  }) async {
    if (method != 'POST' && equals.isEmpty) {
      throw ArgumentError('Writes require a row filter.');
    }
    return _list(
      await sendJson(
        _table(table),
        token: token,
        method: method,
        query: {
          ..._filters(equals),
          'select': _select(columns),
          if (conflictOn != null) 'on_conflict': checkedIdentifier(conflictOn),
        },
        body: data,
        prefer: conflictOn == null
            ? 'return=representation'
            : 'return=representation,resolution=$resolution',
      ),
    );
  }

  String _table(String name) => '/rest/v1/${checkedIdentifier(name)}';

  String _select(Set<String> columns) {
    if (columns.isEmpty) throw ArgumentError('Select explicit columns.');
    return columns.map(checkedIdentifier).join(',');
  }

  Map<String, String> _filters(Map<String, Object> equals) => {
    for (final entry in equals.entries)
      checkedIdentifier(entry.key): 'eq.${entry.value}',
  };

  List<OfflineData> _list(Object? response) =>
      (response as List).cast<OfflineData>();

  void close() => _client.close();
}
