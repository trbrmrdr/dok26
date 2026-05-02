import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_records.dart';
import '../services/local_database_backend.dart';
import '../services/source_app_identity_service.dart';

class RuntimeLogSanitizer {
  RuntimeLogSanitizer._();

  static const int _maxStringLength = 1200;
  static const int _maxStackLength = 4000;
  static const int _maxMapKeys = 32;
  static const int _maxListItems = 16;

  static String normalizeScope(String scope) {
    final trimmed = scope.trim();
    if (trimmed.isEmpty) {
      return 'runtime';
    }
    return _truncate(_redactSensitiveText(trimmed), 80);
  }

  static String normalizeLevel(String? level,
      {Object? error, String? message}) {
    if (error != null) {
      return 'error';
    }
    final normalized = (level ?? '').trim().toLowerCase();
    if (_allowedLevels.contains(normalized)) {
      return normalized;
    }
    final lowerMessage = (message ?? '').toLowerCase();
    if (lowerMessage.contains('failed') ||
        lowerMessage.contains('error') ||
        lowerMessage.contains('unavailable')) {
      return 'warn';
    }
    return 'info';
  }

  static String sanitizeMessage(String message) {
    return _truncate(_redactSensitiveText(message.trim()), _maxStringLength);
  }

  static List<String> sanitizeTags(Iterable<String> tags) {
    final result = <String>[];
    for (final tag in tags) {
      final normalized = _truncate(
        _redactSensitiveText(tag.trim().toLowerCase()),
        64,
      );
      if (normalized.isEmpty || result.contains(normalized)) {
        continue;
      }
      result.add(normalized);
      if (result.length >= 16) {
        break;
      }
    }
    return result;
  }

  static Map<String, Object?> sanitizeContext(
    Map<String, Object?> context, {
    Object? error,
    StackTrace? stackTrace,
  }) {
    final merged = <String, Object?>{
      ...context,
      if (error != null) 'error': error.toString(),
      if (stackTrace != null) 'stackTrace': stackTrace.toString(),
    };
    return sanitizeMap(merged);
  }

  static Map<String, Object?> sanitizeMap(Map<dynamic, dynamic> value) {
    final result = <String, Object?>{};
    var added = 0;
    for (final entry in value.entries) {
      if (added >= _maxMapKeys) {
        result['...'] = '${value.length - added} more keys';
        break;
      }
      final key = _truncate(_redactSensitiveText(entry.key.toString()), 80);
      result[key] = isSensitiveKey(key)
          ? '<redacted>'
          : sanitizeValue(
              entry.value,
              depth: 1,
              maxStringLength:
                  key == 'stackTrace' ? _maxStackLength : _maxStringLength,
            );
      added += 1;
    }
    return result;
  }

  static Object? sanitizeValue(
    Object? value, {
    int depth = 0,
    int maxStringLength = _maxStringLength,
  }) {
    if (value == null || value is num || value is bool) {
      return value;
    }
    if (value is DateTime) {
      return value.toUtc().toIso8601String();
    }
    if (value is String) {
      return _truncate(_redactSensitiveText(value), maxStringLength);
    }
    if (value is Map) {
      if (depth >= 4) {
        return 'Map(keys: ${value.length})';
      }
      final result = <String, Object?>{};
      var added = 0;
      for (final entry in value.entries) {
        if (added >= _maxMapKeys) {
          result['...'] = '${value.length - added} more keys';
          break;
        }
        final key = _truncate(_redactSensitiveText(entry.key.toString()), 80);
        result[key] = isSensitiveKey(key)
            ? '<redacted>'
            : sanitizeValue(entry.value, depth: depth + 1);
        added += 1;
      }
      return result;
    }
    if (value is Iterable) {
      if (depth >= 3) {
        return 'List(length: ${value.length})';
      }
      final result = <Object?>[];
      var added = 0;
      for (final item in value) {
        if (added >= _maxListItems) {
          result.add('${value.length - added} more items');
          break;
        }
        result.add(sanitizeValue(item, depth: depth + 1));
        added += 1;
      }
      return result;
    }
    return _truncate(_redactSensitiveText(value.toString()), maxStringLength);
  }

  static bool isSensitiveKey(String key) {
    final lower = key.toLowerCase();
    return lower == 'authorization' ||
        lower == 'x-watch-guard-key' ||
        lower == 'x-ingest-key' ||
        lower.contains('token') ||
        lower.contains('password') ||
        lower.contains('secret') ||
        lower.contains('api_key') ||
        lower.contains('api-key') ||
        lower == 'apikey' ||
        lower == 'devicekey' ||
        lower == 'device_key' ||
        lower == 'stabledevicekey' ||
        lower == 'stable_device_key' ||
        lower == 'serverstabledevicekey';
  }

  static const Set<String> _allowedLevels = <String>{
    'debug',
    'info',
    'warn',
    'error',
    'fatal',
  };

  static String _redactSensitiveText(String value) {
    var next = value.replaceAll(
      RegExp(r'Bearer\s+[A-Za-z0-9._~+/=-]+', caseSensitive: false),
      'Bearer <redacted>',
    );
    next = next.replaceAllMapped(
      RegExp(
        r'(authorization|deviceKey|device_key|stableDeviceKey|stable_device_key|token|password|secret|api[_-]?key)(\s*[:=]\s*)("[^"]*"|[^&\s,}]+)',
        caseSensitive: false,
      ),
      (match) => '${match.group(1)}${match.group(2)}<redacted>',
    );
    return next;
  }

  static String _truncate(String value, int maxLength) {
    if (value.length <= maxLength) {
      return value;
    }
    return '${value.substring(0, maxLength)}...';
  }
}

class RuntimeLogStore {
  RuntimeLogStore._();

  static const String _legacyPendingKey = 'watch_guard.runtime_logs.pending.v1';
  static const Object _suppressInfoPersistenceKey =
      #runtimeLogSuppressInfoPersistence;
  static const Duration _noisyInfoThrottleWindow = Duration(minutes: 5);

  static Future<void> _writeQueue = Future<void>.value();
  static Future<LocalDatabaseBackend>? _databaseFuture;
  static final Map<String, DateTime> _lastNoisyInfoAt = <String, DateTime>{};
  static int _runtimeLogSequence = 0;

  static Future<T> runWithInfoPersistenceSuppressed<T>(
    Future<T> Function() action,
  ) {
    return runZoned<Future<T>>(
      action,
      zoneValues: <Object, Object?>{
        _suppressInfoPersistenceKey: true,
      },
    );
  }

  static Future<void> appendEvent({
    required String scope,
    required String message,
    String? level,
    Iterable<String> tags = const <String>[],
    Map<String, Object?> context = const <String, Object?>{},
    Object? error,
    StackTrace? stackTrace,
    DateTime? recordedAtUtc,
  }) {
    final normalizedLevel = RuntimeLogSanitizer.normalizeLevel(
      level,
      error: error,
      message: message,
    );
    if (_infoPersistenceSuppressed && !_isWarningOrWorse(normalizedLevel)) {
      return Future<void>.value();
    }

    final now = DateTime.now().toUtc();
    if (!_isWarningOrWorse(normalizedLevel) &&
        _shouldThrottleNoisyInfo(
          scope: scope,
          message: message,
          now: now,
        )) {
      return Future<void>.value();
    }
    final recordedAt = (recordedAtUtc ?? now).toUtc();
    final record = RuntimeLogRecord(
      id: _nextRuntimeLogId(recordedAt),
      recordedAtIso: recordedAt.toIso8601String(),
      createdAtIso: now.toIso8601String(),
      scope: RuntimeLogSanitizer.normalizeScope(scope),
      level: normalizedLevel,
      message: RuntimeLogSanitizer.sanitizeMessage(message),
      tags: RuntimeLogSanitizer.sanitizeTags(tags),
      context: RuntimeLogSanitizer.sanitizeContext(
        context,
        error: error,
        stackTrace: stackTrace,
      ),
      uploadState: 'queued',
      uploadedAtIso: null,
      uploadAttemptCount: 0,
    );
    if (record.message.isEmpty) {
      return Future<void>.value();
    }
    return append(record);
  }

  static Future<void> append(RuntimeLogRecord record) {
    _writeQueue =
        _writeQueue.catchError((_) {}).then((_) => _appendRecord(record));
    return _writeQueue;
  }

  static Future<List<RuntimeLogRecord>> loadPending({int limit = 30}) async {
    final database = await _database();
    final records = await database.loadPendingRuntimeLogs(limit: limit);
    return records
        .where((item) => item.id.isNotEmpty && item.message.isNotEmpty)
        .toList(growable: false);
  }

  static Future<List<RuntimeLogRecord>> loadRecent({int limit = 100}) async {
    final database = await _database();
    return database.loadRecentRuntimeLogs(limit: limit);
  }

  static Future<RuntimeLogUploadStats> loadUploadStats() async {
    final database = await _database();
    return RuntimeLogUploadStats.fromUploadStates(
      await database.countRuntimeLogsByUploadState(),
    );
  }

  static Future<void> markUploaded(
    List<String> ids, {
    String? uploadedAtIso,
  }) async {
    if (ids.isEmpty) {
      return;
    }
    final database = await _database();
    await database.markRuntimeLogsUploaded(
      ids,
      uploadedAtIso: uploadedAtIso ?? DateTime.now().toUtc().toIso8601String(),
    );
  }

  static Future<void> markRetryable(List<String> ids) async {
    if (ids.isEmpty) {
      return;
    }
    final database = await _database();
    await database.markRuntimeLogsRetryable(ids);
  }

  static Future<void> clear() async {
    await _writeQueue.catchError((_) {});
    final database = await _database();
    await database.clearRuntimeLogs();
  }

  static Future<void> _appendRecord(RuntimeLogRecord record) async {
    try {
      final database = await _database();
      final identity = await SourceAppIdentityService.current();
      await database.insertRuntimeLog(
        record.copyWith(
          sourceAppVersion: record.sourceAppVersion.trim().isEmpty
              ? identity.appVersion
              : record.sourceAppVersion,
          sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
              ? identity.packageName
              : record.sourceAppPackageName,
        ),
      );
    } catch (_) {
      // Logging must never break the runtime path that emitted the log.
    }
  }

  static Future<LocalDatabaseBackend> _database() {
    final existing = _databaseFuture;
    if (existing != null) {
      return existing;
    }
    final created = _createDatabase();
    _databaseFuture = created;
    return created;
  }

  static Future<LocalDatabaseBackend> _createDatabase() async {
    try {
      final database = await createLocalDatabaseBackend();
      await _migrateLegacyPending(database);
      return database;
    } catch (_) {
      _databaseFuture = null;
      rethrow;
    }
  }

  static Future<void> _migrateLegacyPending(
    LocalDatabaseBackend database,
  ) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_legacyPendingKey);
      if (raw == null || raw.isEmpty) {
        return;
      }
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        await prefs.remove(_legacyPendingKey);
        return;
      }
      for (final item in decoded.whereType<Map<dynamic, dynamic>>()) {
        final record = _legacyRecordFromJson(item.cast<String, dynamic>());
        if (record.id.isNotEmpty && record.message.isNotEmpty) {
          await database.insertRuntimeLog(record);
        }
      }
      await prefs.remove(_legacyPendingKey);
    } catch (_) {
      // Legacy migration is best-effort; new SQLite writes still continue.
    }
  }

  static RuntimeLogRecord _legacyRecordFromJson(Map<String, dynamic> json) {
    final recordedAtIso = json['recordedAtIso'] as String? ?? '';
    final context = <String, Object?>{
      if (json['error'] != null) 'error': json['error'].toString(),
      if (json['stackTrace'] != null)
        'stackTrace': json['stackTrace'].toString(),
    };
    return RuntimeLogRecord(
      id: json['id'] as String? ?? '',
      recordedAtIso: recordedAtIso,
      createdAtIso: recordedAtIso,
      scope: RuntimeLogSanitizer.normalizeScope(
        json['scope'] as String? ?? 'runtime',
      ),
      level: RuntimeLogSanitizer.normalizeLevel(
        json['level'] as String?,
        message: json['message'] as String? ?? '',
        error: json['error'],
      ),
      message: RuntimeLogSanitizer.sanitizeMessage(
        json['message'] as String? ?? '',
      ),
      tags: const <String>[],
      context: RuntimeLogSanitizer.sanitizeMap(context),
      uploadState: 'queued',
      uploadedAtIso: null,
      uploadAttemptCount: 0,
    );
  }

  static bool get _infoPersistenceSuppressed =>
      Zone.current[_suppressInfoPersistenceKey] == true;

  static bool _isWarningOrWorse(String level) =>
      level == 'warn' || level == 'error' || level == 'fatal';

  static bool _shouldThrottleNoisyInfo({
    required String scope,
    required String message,
    required DateTime now,
  }) {
    final lower = message.toLowerCase();
    final isNoisy = lower.contains('tick') ||
        lower.startsWith('module=') ||
        lower.contains('skipped') ||
        lower.contains('no pending rows') ||
        lower.contains('still fresh enough');
    if (!isNoisy) {
      return false;
    }
    final key = '${RuntimeLogSanitizer.normalizeScope(scope)}|'
        '${RuntimeLogSanitizer.sanitizeMessage(message)}';
    final last = _lastNoisyInfoAt[key];
    if (last != null && now.difference(last) < _noisyInfoThrottleWindow) {
      return true;
    }
    _lastNoisyInfoAt[key] = now;
    return false;
  }

  static String _nextRuntimeLogId(DateTime now) {
    _runtimeLogSequence += 1;
    return 'rt-${now.microsecondsSinceEpoch}-$_runtimeLogSequence';
  }
}

class RuntimeLogUploadStats {
  const RuntimeLogUploadStats({
    required this.sentCount,
    required this.pendingCount,
    required this.failedCount,
    required this.totalCount,
  });

  final int sentCount;
  final int pendingCount;
  final int failedCount;
  final int totalCount;

  factory RuntimeLogUploadStats.empty() {
    return const RuntimeLogUploadStats(
      sentCount: 0,
      pendingCount: 0,
      failedCount: 0,
      totalCount: 0,
    );
  }

  factory RuntimeLogUploadStats.fromUploadStates(Map<String, int> states) {
    var sent = 0;
    var pending = 0;
    var failed = 0;
    var total = 0;
    for (final entry in states.entries) {
      final state = entry.key.trim();
      final count = entry.value < 0 ? 0 : entry.value;
      total += count;
      if (state == 'uploaded') {
        sent += count;
      } else if (state.contains('failed') || state == 'error') {
        failed += count;
      } else {
        pending += count;
      }
    }
    return RuntimeLogUploadStats(
      sentCount: sent,
      pendingCount: pending,
      failedCount: failed,
      totalCount: total,
    );
  }
}
