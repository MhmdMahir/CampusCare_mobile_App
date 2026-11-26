import 'package:flutter_test/flutter_test.dart';

import 'package:campus_care_app/admin/services/account_service.dart';
import 'package:campus_care_app/shared/models/app_user.dart';

void main() {
  test('valid_rows', () {
    final rows = parseAccountsCsv(
      'id,name,role\n2304512,Tan Mei Ling,student\n1001088,Chong Wai Kit,Staff',
    );
    expect(rows.length, 2);
    expect(rows.every((r) => r.isValid), isTrue);
    expect(rows[0].user!.email, '2304512@tarc.edu.my');
    expect(rows[0].user!.role, UserRole.student);
    expect(rows[0].user!.campusId, '2304512');
    expect(rows[0].line, 2);
    expect(rows[1].user!.role, UserRole.staff);
  });

  test('excel_export_parses', () {
    final rows = parseAccountsCsv(
      '﻿id,name,role\r\n2304512, Tan Mei Ling ,student\r\n\r\n',
    );
    expect(rows.length, 1);
    expect(rows.single.isValid, isTrue);
    expect(rows.single.user!.name, 'Tan Mei Ling');
  });

  test('row_errors', () {
    final rows = parseAccountsCsv(
      'id,name,role\n'
      ',X,student\n'
      '12ab,X,student\n'
      '2304513,,student\n'
      '2304514,X,boss\n'
      '2304512,A,student\n'
      '2304512,A,student',
    );
    expect(rows.map((r) => r.error).toList(), [
      'id must be 5+ digits',
      'id must be 5+ digits',
      'name is required',
      'unknown role',
      null,
      'duplicate id',
    ]);
  });

  test('bad_header', () {
    expect(
      () => parseAccountsCsv('name,email,role\nA,a@x.com,student'),
      throwsA(isA<FormatException>()),
    );
  });
}
