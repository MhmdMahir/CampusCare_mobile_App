import 'dart:convert';

import '../../shared/models/app_user.dart';

class CsvRow {
  const CsvRow({
    required this.line,
    required this.id,
    required this.name,
    this.user,
    this.error,
  });

  final int line;
  final String id;
  final String name;
  final AppUser? user;
  final String? error;

  bool get isValid => user != null;
}

final _digits = RegExp(r'^[0-9]{5,}$');

List<CsvRow> parseAccountsCsv(String text) {
  final lines = text.replaceFirst('﻿', '').split(RegExp(r'\r?\n'));
  final header = lines.first.split(',').map((c) => c.trim().toLowerCase());
  if (header.take(3).join(',') != 'id,name,role') {
    throw const FormatException('Header must be id,name,role');
  }
  final roles = UserRole.values.asNameMap();
  final seen = <String>{};
  final rows = <CsvRow>[];
  for (var i = 1; i < lines.length; i++) {
    if (lines[i].trim().isEmpty) continue;
    final cells = [...lines[i].split(',').map((c) => c.trim()), '', '', ''];
    final (id, name, role) = (
      cells[0],
      cells[1],
      roles[cells[2].toLowerCase()],
    );
    final error = !_digits.hasMatch(id)
        ? 'id must be 5+ digits'
        : name.isEmpty
        ? 'name is required'
        : role == null
        ? 'unknown role'
        : !seen.add(id)
        ? 'duplicate id'
        : null;
    rows.add(
      CsvRow(
        line: i + 1,
        id: id,
        name: name,
        error: error,
        user: error == null
            ? AppUser(
                name: name,
                email: '$id@tarc.edu.my',
                role: role!,
                campusId: id,
              )
            : null,
      ),
    );
  }
  return rows;
}

List<CsvRow> parseAccountsCsvBytes(List<int> bytes) {
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    throw const FormatException('Save the file as CSV UTF-8');
  }
  return parseAccountsCsv(text);
}
