import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/journal_entry.dart';

class StorageService {
  static const _key = 'personal_journal_entries';

  Future<List<JournalEntry>> loadEntries() async {
    final prefs = await SharedPreferences.getInstance();
    final s = prefs.getString(_key);
    if (s == null || s.isEmpty) return [];
    try {
      final List parsed = jsonDecode(s);
      return parsed.map((e) => JournalEntry.fromJson(e)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveEntries(List<JournalEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final data = entries.map((e) => e.toJson()).toList();
    await prefs.setString(_key, jsonEncode(data));
  }
}
