import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:campus_care_app/maintenance/models/completion_form.dart';
import 'package:campus_care_app/maintenance/utils/errors.dart';

void main() {
  group('completion photos', () {
    test('needs between 1 and 3 photos', () {
      expect(CompletionForm.validatePhotos(0), isNotNull);
      expect(CompletionForm.validatePhotos(1), isNull);
      expect(CompletionForm.validatePhotos(3), isNull);
      expect(CompletionForm.validatePhotos(4), isNotNull);
    });

    test('rejects empty and oversized photos', () {
      expect(CompletionForm.validatePhotoSize(0), isNotNull);
      expect(CompletionForm.validatePhotoSize(500 * 1024), isNull);
      expect(
        CompletionForm.validatePhotoSize(CompletionForm.maxPhotoBytes + 1),
        isNotNull,
      );
    });
  });

  group('work done text', () {
    test('is required', () {
      expect(CompletionForm.validateDetails('   '),
          'Describe the work you did.');
    });

    test('needs at least 10 characters after trimming', () {
      expect(CompletionForm.validateDetails('  fixed it  '), isNotNull);
      expect(CompletionForm.validateDetails('Replaced the washer'), isNull);
    });

    test('has a maximum length', () {
      expect(CompletionForm.validateDetails('a' * 1001), isNotNull);
      expect(CompletionForm.validateDetails('a' * 1000), isNull);
    });
  });

  group('friendly error messages', () {
    test('no internet', () {
      expect(
        friendlyError(Exception('SocketException: Failed host lookup')),
        noInternetMessage,
      );
    });

    test('timeout', () {
      expect(friendlyError(TimeoutException('slow')),
          contains('took too long'));
    });

    test('permission denied', () {
      expect(
        friendlyError(PostgrestException(message: 'denied', code: '42501')),
        'You don\'t have permission to do this.',
      );
    });

    test('our own messages pass through unchanged', () {
      expect(friendlyError(const AppException('Task gone.')), 'Task gone.');
    });

    test('anything else gets a general message, never raw text', () {
      final message = friendlyError(StateError('internal detail'));
      expect(message, isNot(contains('internal detail')));
    });
  });
}
