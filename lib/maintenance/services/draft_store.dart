import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/completion_draft.dart';

class DraftStore {
  static String _key(String taskId) => 'completion_draft_$taskId';

  Future<CompletionDraft?> load(String taskId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(taskId));
    if (raw == null) return null;
    try {
      final draft =
          CompletionDraft.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      return draft.isEmpty ? null : draft;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(String taskId, CompletionDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(taskId), jsonEncode(draft.toJson()));
  }

  Future<void> clear(String taskId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key(taskId));
  }
}
