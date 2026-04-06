import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/meeting/models/call_record.dart';

/// Persists the last [_maxRecords] completed calls to SharedPreferences.
///
/// Only Agent-side calls are saved (Clients don't own the meeting credentials).
/// Records are stored newest-first so index 0 is always the most recent call.
class CallHistoryService {
  static const String _key = 'hipster_call_history';
  static const int _maxRecords = 2;

  /// Prepend [record] to the stored list, keeping at most [_maxRecords].
  Future<void> save(CallRecord record) async {
    final prefs = await SharedPreferences.getInstance();
    final history = await load();
    history.insert(0, record);
    final trimmed = history.take(_maxRecords).toList();
    final encoded = trimmed.map((r) => jsonEncode(r.toJson())).toList();
    await prefs.setStringList(_key, encoded);
  }

  /// Returns stored records newest-first. Returns [] if none saved yet.
  Future<List<CallRecord>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = prefs.getStringList(_key) ?? [];
    return encoded
        .map((s) => CallRecord.fromJson(jsonDecode(s) as Map<String, dynamic>))
        .toList();
  }

  /// Removes all stored records (used in tests / reset flows).
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
