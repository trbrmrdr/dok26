import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:shared_preferences/shared_preferences.dart';

import 'app_debug_console.dart';

class RuntimeLogRecord {
  const RuntimeLogRecord({
    required this.id,
    required this.scope,
    required this.level,
    required this.message,
    required this.recordedAtIso,
    required this.error,
    required this.stackTrace,
  });

  final String id;
  final String scope;
  final String level;
  final String message;
  final String recordedAtIso;
  final String? error;
  final String? stackTrace;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'scope': scope,
        'level': level,
        'message': message,
        'recordedAtIso': recordedAtIso,
        'error': error,
        'stackTrace': stackTrace,
      };

  factory RuntimeLogRecord.fromJson(Map<String, dynamic> json) {
    return RuntimeLogRecord(
      id: json['id'] as String? ?? '',
      scope: json['scope'] as String? ?? 'runtime',
      level: json['level'] as String? ?? 'info',
      message: json['message'] as String? ?? '',
      recordedAtIso: json['recordedAtIso'] as String? ?? '',
      error: json['error'] as String?,
      stackTrace: json['stackTrace'] as String?,
    );
  }
}

class RuntimeLogStore {
  RuntimeLogStore._();

  static const String _pendingKey = 'watch_guard.runtime_logs.pending.v1';
  static const int _maxPending = 500;
  static Future<void> _writeQueue = Future<void>.value();

  static Future<void> append(RuntimeLogRecord record) {
    _writeQueue = _writeQueue.then((_) => _appendRecord(record));
    return _writeQueue;
  }

  static Future<void> _appendRecord(RuntimeLogRecord record) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final records = await _loadRecords(prefs);
      records.add(record);
      if (records.length > _maxPending) {
        records.removeRange(0, records.length - _maxPending);
      }
      await prefs.setString(
        _pendingKey,
        jsonEncode(records.map((item) => item.toJson()).toList()),
      );
    } catch (_) {
      // Logging must never break the runtime path that emitted the log.
    }
  }

  static Future<List<RuntimeLogRecord>> loadPending({int limit = 30}) async {
    final prefs = await SharedPreferences.getInstance();
    final records = await _loadRecords(prefs);
    records.removeWhere((item) => item.id.isEmpty || item.message.isEmpty);
    records.sort(
      (left, right) => left.recordedAtIso.compareTo(right.recordedAtIso),
    );
    return records.take(limit).toList(growable: false);
  }

  static Future<void> markUploaded(List<String> ids) async {
    if (ids.isEmpty) {
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    final uploaded = ids.toSet();
    final records = await _loadRecords(prefs);
    records.removeWhere((item) => uploaded.contains(item.id));
    await prefs.setString(
      _pendingKey,
      jsonEncode(records.map((item) => item.toJson()).toList()),
    );
  }

  static Future<List<RuntimeLogRecord>> _loadRecords(
    SharedPreferences prefs,
  ) async {
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) {
      return <RuntimeLogRecord>[];
    }

    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) {
        return <RuntimeLogRecord>[];
      }
      return decoded
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (item) => RuntimeLogRecord.fromJson(item.cast<String, dynamic>()),
          )
          .toList(growable: true);
    } catch (_) {
      return <RuntimeLogRecord>[];
    }
  }
}

int _runtimeLogSequence = 0;

String _nextRuntimeLogId(DateTime now) {
  _runtimeLogSequence += 1;
  return 'rt-${now.microsecondsSinceEpoch}-$_runtimeLogSequence';
}

bool _shouldPersistRuntimeLog({
  required String scope,
  required String message,
  required Object? error,
}) {
  if (error != null) {
    return true;
  }

  final normalized = message.toLowerCase();
  if (normalized.contains('failed') ||
      normalized.contains('suspicious') ||
      normalized.contains('error')) {
    return true;
  }

  if (scope == 'perm') {
    return normalized.contains('action') || normalized.contains('unsupported');
  }
  if (scope == 'gps') {
    return normalized.contains('persisted') ||
        normalized.contains('requesting');
  }
  if (scope == 'watch') {
    return normalized.contains('sync finished') ||
        normalized.contains('switching refresh flow');
  }
  if (scope == 'bg') {
    return normalized.contains('background runtime started') ||
        normalized.contains('persisted') ||
        normalized.contains('sync finished');
  }

  return false;
}

void runtimeLog(
  String scope,
  String message, {
  Object? error,
  StackTrace? stackTrace,
}) {
  final now = DateTime.now().toUtc();
  final line = '[$scope] $message';
  AppDebugConsole.log(
    scope,
    message,
    error: error,
    stackTrace: stackTrace,
  );
  if (_shouldPersistRuntimeLog(
    scope: scope,
    message: message,
    error: error,
  )) {
    unawaited(
      RuntimeLogStore.append(
        RuntimeLogRecord(
          id: _nextRuntimeLogId(now),
          scope: scope,
          level: error == null ? 'info' : 'error',
          message: message,
          recordedAtIso: now.toIso8601String(),
          error: error?.toString(),
          stackTrace: stackTrace?.toString(),
        ),
      ),
    );
  }
  developer.log(
    line,
    name: 'WatchGuardRuntime',
    error: error,
    stackTrace: stackTrace,
  );
  // ignore: avoid_print
  print('WG_RUNTIME $line');
  if (error != null) {
    // ignore: avoid_print
    print('WG_RUNTIME [$scope] error: $error');
  }
  if (stackTrace != null) {
    // ignore: avoid_print
    print('WG_RUNTIME [$scope] stack: $stackTrace');
  }
}
