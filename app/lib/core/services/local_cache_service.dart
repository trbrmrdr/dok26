import 'dart:convert';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/forms.dart';
import '../models/server_sync_state.dart';
import '../models/ward.dart';

void _bootLog(String message) {
  developer.log(message, name: 'WatchGuardBoot');
  // ignore: avoid_print
  print('WG_BOOT $message');
}

class AppPrefsStore {
  static const String _prefsStateKey = 'watch_guard.prefs_state.v2';
  static const String _deviceRuntimeKey = 'watch_guard.device_runtime.v2';
  static const String _uiSummaryKey = 'watch_guard.ui_summary.v2';
  static const String _permissionLifecycleKey =
      'watch_guard.permission_lifecycle.v1';
  static const String _permissionCenterStateKey =
      'watch_guard.permission_center.v1';
  static const String _notificationMarksKey =
      'watch_guard.notification_marks.v1';
  static const String _appInstallIdKey = 'watch_guard.app_install_id.v1';
  static const String _serverSyncStateKey = 'watch_guard.server_sync_state.v1';
  static const String _serverDeviceIdKey = 'watch_guard.server_device_id.v1';
  static const String _serverStableDeviceKey =
      'watch_guard.server_stable_device_key.v1';
  static const String _serverRegisteredAtIsoKey =
      'watch_guard.server_registered_at_iso.v1';
  static const String _serverDeviceUploadKey =
      'watch_guard.server_device_upload_key.v1';
  static const String _legacySnapshotKey = 'watch_guard.snapshot.v1';

  static Future<String>? _appInstallIdFuture;
  static Future<String>? _serverStableDeviceKeyFuture;

  static Future<AppPrefsState> loadPrefsState() async {
    _bootLog('prefs: loadPrefsState getInstance start');
    final prefs = await SharedPreferences.getInstance();
    _bootLog('prefs: loadPrefsState getInstance complete');
    final raw = prefs.getString(_prefsStateKey);
    if (raw != null && raw.isNotEmpty) {
      return AppPrefsState.fromJson(_decode(raw));
    }

    final legacy = _loadLegacySnapshot(prefs);
    if (legacy != null) {
      final prefsJson =
          (legacy['prefsState'] as Map<dynamic, dynamic>? ?? legacy)
              .cast<String, dynamic>();
      return AppPrefsState.fromJson(prefsJson);
    }

    return AppPrefsState.seed();
  }

  static Future<DeviceRuntimeState> loadDeviceRuntime() async {
    _bootLog('prefs: loadDeviceRuntime getInstance start');
    final prefs = await SharedPreferences.getInstance();
    _bootLog('prefs: loadDeviceRuntime getInstance complete');
    final raw = prefs.getString(_deviceRuntimeKey);
    if (raw != null && raw.isNotEmpty) {
      return DeviceRuntimeState.fromJson(_decode(raw));
    }

    final legacy = _loadLegacySnapshot(prefs);
    if (legacy != null) {
      final runtimeJson =
          (legacy['deviceRuntime'] as Map<dynamic, dynamic>? ?? legacy)
              .cast<String, dynamic>();
      return DeviceRuntimeState.fromJson(runtimeJson);
    }

    return DeviceRuntimeState.empty();
  }

  static Future<UiSummaryState> loadUiSummary() async {
    _bootLog('prefs: loadUiSummary getInstance start');
    final prefs = await SharedPreferences.getInstance();
    _bootLog('prefs: loadUiSummary getInstance complete');
    final raw = prefs.getString(_uiSummaryKey);
    if (raw != null && raw.isNotEmpty) {
      final loaded = UiSummaryState.fromJson(_decode(raw));
      return loaded.wards.isEmpty ? UiSummaryState.seed() : loaded;
    }

    final legacy = _loadLegacySnapshot(prefs);
    if (legacy != null) {
      final summaryJson =
          (legacy['uiSummary'] as Map<dynamic, dynamic>? ?? legacy)
              .cast<String, dynamic>();
      final loaded = UiSummaryState.fromJson(summaryJson);
      return loaded.wards.isEmpty ? UiSummaryState.seed() : loaded;
    }

    return UiSummaryState.seed();
  }

  static Future<void> savePrefsState(AppPrefsState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsStateKey, jsonEncode(state.toJson()));
  }

  static Future<void> saveDeviceRuntime(DeviceRuntimeState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_deviceRuntimeKey, jsonEncode(state.toJson()));
  }

  static Future<void> saveUiSummary(UiSummaryState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_uiSummaryKey, jsonEncode(state.toJson()));
  }

  static Future<ServerSyncState> loadServerSyncState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final raw = prefs.getString(_serverSyncStateKey);
    if (raw != null && raw.isNotEmpty) {
      return ServerSyncState.fromJson(_decode(raw));
    }

    final legacyDeviceId = prefs.getString(_serverDeviceIdKey) ?? '';
    final legacyStableKey = prefs.getString(_serverStableDeviceKey) ?? '';
    final legacyRegisteredAt = prefs.getString(_serverRegisteredAtIsoKey) ?? '';
    if (legacyDeviceId.isNotEmpty ||
        legacyStableKey.isNotEmpty ||
        legacyRegisteredAt.isNotEmpty) {
      return ServerSyncState.empty().copyWith(
        serverDeviceId: legacyDeviceId,
        serverStableDeviceKey: legacyStableKey,
        registeredAtIso: legacyRegisteredAt,
      );
    }

    return ServerSyncState.empty();
  }

  static Future<void> saveServerSyncState(ServerSyncState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final currentRaw = prefs.getString(_serverSyncStateKey);
    final current = currentRaw == null || currentRaw.isEmpty
        ? null
        : ServerSyncState.fromJson(_decode(currentRaw));
    final next = _mergeServerSyncStateForSave(current, state);
    await prefs.setString(_serverSyncStateKey, jsonEncode(next.toJson()));
    await prefs.setString(_serverDeviceIdKey, next.serverDeviceId);
    await prefs.setString(
      _serverStableDeviceKey,
      next.serverStableDeviceKey,
    );
    await prefs.setString(_serverRegisteredAtIsoKey, next.registeredAtIso);
  }

  static ServerSyncState _mergeServerSyncStateForSave(
    ServerSyncState? current,
    ServerSyncState next,
  ) {
    if (current == null) {
      return next;
    }

    var merged = next;
    if (_isIsoAfter(
      current.lastSuccessfulUploadAtIso,
      merged.lastSuccessfulUploadAtIso,
    )) {
      merged = merged.copyWith(
        lastSuccessfulUploadAtIso: current.lastSuccessfulUploadAtIso,
      );
    }
    if (_isIsoAfter(current.lastUploadAtIso, merged.lastUploadAtIso)) {
      merged = merged.copyWith(
        lastUploadStatus: current.lastUploadStatus,
        lastUploadError: current.lastUploadError,
        lastUploadAtIso: current.lastUploadAtIso,
      );
    }
    if (current.serverStableDeviceKey.trim().isNotEmpty &&
        merged.serverStableDeviceKey.trim().isEmpty) {
      merged = merged.copyWith(
        serverStableDeviceKey: current.serverStableDeviceKey.trim(),
      );
    }
    return merged;
  }

  static bool _isIsoAfter(String left, String right) {
    final leftDate = DateTime.tryParse(left)?.toUtc();
    final rightDate = DateTime.tryParse(right)?.toUtc();
    if (leftDate == null) {
      return false;
    }
    if (rightDate == null) {
      return true;
    }
    return leftDate.isAfter(rightDate);
  }

  static Future<Map<String, bool>> loadRequestedPermissionMap() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_permissionLifecycleKey);
    if (raw == null || raw.isEmpty) {
      return <String, bool>{};
    }

    final decoded = _decode(raw);
    return decoded.map(
      (key, value) => MapEntry(key, value == true),
    );
  }

  static Future<bool> hasRequestedPermission(String permissionId) async {
    final requested = await loadRequestedPermissionMap();
    return requested[permissionId] == true;
  }

  static Future<void> markPermissionRequested(String permissionId) async {
    final prefs = await SharedPreferences.getInstance();
    final next = <String, bool>{
      ...await loadRequestedPermissionMap(),
      permissionId: true,
    };
    await prefs.setString(_permissionLifecycleKey, jsonEncode(next));
  }

  static Future<String> loadOrCreateAppInstallId() {
    final active = _appInstallIdFuture;
    if (active != null) {
      return active;
    }

    final future = _loadOrCreateAppInstallId();
    _appInstallIdFuture = future;
    return future.whenComplete(() {
      _appInstallIdFuture = null;
    });
  }

  static Future<String> _loadOrCreateAppInstallId() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final existing = prefs.getString(_appInstallIdKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }

    final random = Random();
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final suffix = List<String>.generate(
      18,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    final next =
        'install-${DateTime.now().toUtc().microsecondsSinceEpoch}-$suffix';
    await prefs.setString(_appInstallIdKey, next);
    return next;
  }

  static Future<String> loadOrCreateServerStableDeviceKey() {
    final active = _serverStableDeviceKeyFuture;
    if (active != null) {
      return active;
    }

    final future = _loadOrCreateServerStableDeviceKey();
    _serverStableDeviceKeyFuture = future;
    return future.whenComplete(() {
      _serverStableDeviceKeyFuture = null;
    });
  }

  static Future<String> _loadOrCreateServerStableDeviceKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final existing = prefs.getString(_serverStableDeviceKey);
    if (existing != null && existing.trim().isNotEmpty) {
      return existing.trim();
    }

    final appInstallId = await loadOrCreateAppInstallId();
    final encodedInstallId =
        base64Url.encode(utf8.encode(appInstallId)).replaceAll('=', '');
    final next = 'wgdev_install_$encodedInstallId';
    await prefs.setString(_serverStableDeviceKey, next);
    return next;
  }

  static Future<String> loadServerDeviceUploadKey() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_serverDeviceUploadKey)?.trim() ?? '';
  }

  static Future<String> loadOrCreateServerDeviceUploadKey() async {
    final existing = await loadServerDeviceUploadKey();
    if (existing.isNotEmpty) {
      return existing;
    }

    final prefs = await SharedPreferences.getInstance();
    final random = Random();
    const alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final suffix = List<String>.generate(
      40,
      (_) => alphabet[random.nextInt(alphabet.length)],
    ).join();
    final next =
        'wgkey-${DateTime.now().toUtc().microsecondsSinceEpoch}-$suffix';
    await prefs.setString(_serverDeviceUploadKey, next);
    return next;
  }

  static Future<bool> hasShownPermissionCenter() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_permissionCenterStateKey);
    if (raw == null || raw.isEmpty) {
      return false;
    }
    if (raw == 'true') {
      return true;
    }

    final decoded = _decode(raw);
    return decoded['shown'] == true;
  }

  static Future<void> markPermissionCenterShown() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _permissionCenterStateKey,
      jsonEncode(
        <String, dynamic>{
          'shown': true,
          'shownAtIso': DateTime.now().toUtc().toIso8601String(),
          'version': 1,
        },
      ),
    );
  }

  static Future<bool> shouldNotifyEvent(
    String key, {
    String? marker,
    int minMinutes = 0,
  }) async {
    final marks = await loadNotificationMarks();
    final current = marks[key];
    if (current == null) {
      return true;
    }

    final currentMarker = current['marker'] as String?;
    if (marker != null && currentMarker == marker) {
      return false;
    }

    if (minMinutes <= 0) {
      return true;
    }

    final sentAtIso = current['sentAtIso'] as String?;
    final sentAt = sentAtIso == null ? null : DateTime.tryParse(sentAtIso);
    if (sentAt == null) {
      return true;
    }

    final elapsed = DateTime.now().toUtc().difference(sentAt.toUtc());
    return elapsed >= Duration(minutes: minMinutes);
  }

  static Future<void> markEventNotified(
    String key, {
    String? marker,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final next = <String, Map<String, dynamic>>{
      ...await loadNotificationMarks(),
      key: <String, dynamic>{
        'marker': marker,
        'sentAtIso': DateTime.now().toUtc().toIso8601String(),
      },
    };
    await prefs.setString(_notificationMarksKey, jsonEncode(next));
  }

  static Future<Map<String, Map<String, dynamic>>>
      loadNotificationMarks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_notificationMarksKey);
    if (raw == null || raw.isEmpty) {
      return <String, Map<String, dynamic>>{};
    }

    final decoded = _decode(raw);
    return decoded.map(
      (key, value) => MapEntry(
        key,
        (value as Map<dynamic, dynamic>).cast<String, dynamic>(),
      ),
    );
  }

  static Map<String, dynamic>? _loadLegacySnapshot(SharedPreferences prefs) {
    final raw = prefs.getString(_legacySnapshotKey);
    if (raw == null || raw.isEmpty) {
      return null;
    }
    return _decode(raw);
  }

  static Map<String, dynamic> _decode(String raw) {
    return (jsonDecode(raw) as Map<dynamic, dynamic>).cast<String, dynamic>();
  }
}
