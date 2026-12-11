import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class AppException implements Exception {
  const AppException(this.message);

  final String message;

  @override
  String toString() => message;
}

const noInternetMessage =
    'No internet connection. Check your connection and try again.';

const _offlineHints = [
  'socketexception',
  'failed host lookup',
  'clientexception',
  'network is unreachable',
  'connection refused',
  'connection closed',
  'xmlhttprequest error',
  'failed to fetch',
];

String friendlyError(Object error) {
  if (error is AppException) return error.message;
  if (error is TimeoutException) {
    return 'The server took too long to respond. Please try again.';
  }

  final text = error.toString().toLowerCase();
  if (_offlineHints.any(text.contains)) return noInternetMessage;
  if (text.contains('realtimesubscribe') || text.contains('channelerror')) {
    return 'Live updates are unavailable right now. Please try again.';
  }

  if (error is PostgrestException) {
    if (error.code == '42501') return 'You don\'t have permission to do this.';
    if (error.code == 'PGRST116') {
      return 'This item could not be found. It may have been removed.';
    }
    if (error.message.contains('cannot be submitted')) {
      return 'This task can no longer be submitted. It may have been '
          'reopened or given to someone else.';
    }
    return 'The server could not complete the request. Please try again.';
  }
  if (error is StorageException) {
    return 'The photo could not be uploaded. Please try again.';
  }
  if (error is AuthException) {
    return 'Your session has expired. Please log in again.';
  }
  return 'Something went wrong. Please try again.';
}

void logError(String where, Object error) {
  debugPrint('[$where] $error');
}
