import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_snapshot.dart';

class LocalCacheService {
  LocalCacheService(this._prefs);

  static const String _snapshotKey = 'watch_guard.snapshot.v1';

  final SharedPreferences _prefs;

  static Future<LocalCacheService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return LocalCacheService(prefs);
  }

  AppSnapshot? loadSnapshot() {
    final raw = _prefs.getString(_snapshotKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return AppSnapshot.fromJson(decoded);
  }

  Future<void> saveSnapshot(AppSnapshot snapshot) {
    return _prefs.setString(_snapshotKey, jsonEncode(snapshot.toJson()));
  }
}
