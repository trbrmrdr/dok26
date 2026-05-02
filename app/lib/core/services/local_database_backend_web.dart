import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/local_records.dart';
import 'local_database_backend.dart';

class _WebLocalDatabaseBackend implements LocalDatabaseBackend {
  _WebLocalDatabaseBackend({
    required SharedPreferences prefs,
    required List<DeviceVitalRecord> vitals,
    required List<DeviceMetricRecord> metrics,
    required List<DeviceLocationRecord> locations,
    required List<DeviceStateRecord> deviceStates,
    required List<RuntimeLogRecord> runtimeLogs,
  })  : _prefs = prefs,
        _vitals = vitals,
        _metrics = metrics,
        _locations = locations,
        _deviceStates = deviceStates,
        _runtimeLogs = runtimeLogs;

  static const String _vitalsKey = 'watch_guard.local_db.vitals.v1';
  static const String _metricsKey = 'watch_guard.local_db.metrics.v1';
  static const String _locationsKey = 'watch_guard.local_db.locations.v1';
  static const String _deviceStatesKey =
      'watch_guard.local_db.device_states.v1';
  static const String _runtimeLogsKey = 'watch_guard.local_db.runtime_logs.v1';
  static const int _maxRecordsPerBucket = 2000;
  static const int _maxRuntimeLogRecords = 5000;

  final SharedPreferences _prefs;
  final List<DeviceVitalRecord> _vitals;
  final List<DeviceMetricRecord> _metrics;
  final List<DeviceLocationRecord> _locations;
  final List<DeviceStateRecord> _deviceStates;
  final List<RuntimeLogRecord> _runtimeLogs;

  @override
  Future<bool> insertLocation(DeviceLocationRecord record) async {
    if (!_isNewMeasuredRecord<DeviceLocationRecord>(
      _locations,
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
      readMeasuredAtIso: (item) => item.measuredAtIso,
      readWardId: (item) => item.wardId,
      readDeviceId: (item) => item.deviceId,
      readSourceAdapterId: (item) => item.sourceAdapterId,
    )) {
      return false;
    }
    _upsertRecord<DeviceLocationRecord>(
      _locations,
      record,
      readId: (item) => item.id,
    );
    _sortRecords<DeviceLocationRecord>(
      _locations,
      readIso: (item) => item.measuredAtIso,
    );
    await _persistLocations();
    return true;
  }

  @override
  Future<bool> insertMetric(DeviceMetricRecord record) async {
    if (!_isNewMeasuredRecord<DeviceMetricRecord>(
      _metrics,
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
      metricKey: record.metricKey,
      readMeasuredAtIso: (item) => item.measuredAtIso,
      readWardId: (item) => item.wardId,
      readDeviceId: (item) => item.deviceId,
      readSourceAdapterId: (item) => item.sourceAdapterId,
      readMetricKey: (item) => item.metricKey,
    )) {
      return false;
    }
    _upsertRecord<DeviceMetricRecord>(
      _metrics,
      record,
      readId: (item) => item.id,
    );
    _sortRecords<DeviceMetricRecord>(
      _metrics,
      readIso: (item) => item.measuredAtIso,
    );
    await _persistMetrics();
    return true;
  }

  @override
  Future<bool> insertDeviceState(DeviceStateRecord record) async {
    _upsertRecord<DeviceStateRecord>(
      _deviceStates,
      record,
      readId: (item) => item.id,
    );
    _sortRecords<DeviceStateRecord>(
      _deviceStates,
      readIso: (item) => item.recordedAtIso,
    );
    await _persistDeviceStates();
    return true;
  }

  @override
  Future<bool> insertRuntimeLog(RuntimeLogRecord record) async {
    _upsertRecord<RuntimeLogRecord>(
      _runtimeLogs,
      record,
      readId: (item) => item.id,
      maxRecords: _maxRuntimeLogRecords,
    );
    _sortRecords<RuntimeLogRecord>(
      _runtimeLogs,
      readIso: (item) => item.recordedAtIso,
    );
    await _persistRuntimeLogs();
    return true;
  }

  @override
  Future<bool> insertVital(DeviceVitalRecord record) async {
    if (!_isNewMeasuredRecord<DeviceVitalRecord>(
      _vitals,
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
      readMeasuredAtIso: (item) => item.measuredAtIso,
      readWardId: (item) => item.wardId,
      readDeviceId: (item) => item.deviceId,
      readSourceAdapterId: (item) => item.sourceAdapterId,
    )) {
      return false;
    }
    _upsertRecord<DeviceVitalRecord>(
      _vitals,
      record,
      readId: (item) => item.id,
    );
    _sortRecords<DeviceVitalRecord>(
      _vitals,
      readIso: (item) => item.measuredAtIso,
    );
    await _persistVitals();
    return true;
  }

  @override
  Future<List<DeviceLocationRecord>> loadRecentLocations({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _filterLocations(wardId: wardId, deviceId: deviceId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DeviceMetricRecord>> loadRecentMetrics({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _filterMetrics(wardId: wardId, deviceId: deviceId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DeviceStateRecord>> loadRecentDeviceStates({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _filterDeviceStates(wardId: wardId, deviceId: deviceId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _filterVitals(wardId: wardId, deviceId: deviceId)
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<RuntimeLogRecord>> loadRecentRuntimeLogs({
    int limit = 100,
  }) async {
    return _runtimeLogs.take(limit).toList(growable: false);
  }

  @override
  Future<List<DeviceVitalRecord>> loadPendingVitals({int limit = 30}) async {
    return _pendingOldestFirst<DeviceVitalRecord>(
      _vitals,
      limit: limit,
      readIso: (item) => item.measuredAtIso,
    );
  }

  @override
  Future<List<DeviceMetricRecord>> loadPendingMetrics({int limit = 30}) async {
    return _pendingOldestFirst<DeviceMetricRecord>(
      _metrics,
      limit: limit,
      readIso: (item) => item.measuredAtIso,
    );
  }

  @override
  Future<List<DeviceLocationRecord>> loadPendingLocations({
    int limit = 30,
  }) async {
    return _pendingOldestFirst<DeviceLocationRecord>(
      _locations,
      limit: limit,
      readIso: (item) => item.measuredAtIso,
    );
  }

  @override
  Future<List<DeviceStateRecord>> loadPendingDeviceStates({
    int limit = 30,
  }) async {
    return _pendingOldestFirst<DeviceStateRecord>(
      _deviceStates,
      limit: limit,
      readIso: (item) => item.recordedAtIso,
    );
  }

  @override
  Future<List<RuntimeLogRecord>> loadPendingRuntimeLogs({
    int limit = 30,
  }) async {
    return _pendingOldestFirst<RuntimeLogRecord>(
      _runtimeLogs,
      limit: limit,
      readIso: (item) => item.recordedAtIso,
    );
  }

  @override
  Future<Map<String, int>> countRuntimeLogsByUploadState() async {
    return _countByUploadState(_runtimeLogs);
  }

  @override
  Future<void> markVitalsUploaded(List<String> ids) async {
    _markUploaded<DeviceVitalRecord>(
      _vitals,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
    await _persistVitals();
  }

  @override
  Future<void> markMetricsUploaded(List<String> ids) async {
    _markUploaded<DeviceMetricRecord>(
      _metrics,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
    await _persistMetrics();
  }

  @override
  Future<void> markLocationsUploaded(List<String> ids) async {
    _markUploaded<DeviceLocationRecord>(
      _locations,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
    await _persistLocations();
  }

  @override
  Future<void> markDeviceStatesUploaded(List<String> ids) async {
    _markUploaded<DeviceStateRecord>(
      _deviceStates,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
    await _persistDeviceStates();
  }

  @override
  Future<void> markRuntimeLogsUploaded(
    List<String> ids, {
    required String uploadedAtIso,
  }) async {
    _markUploaded<RuntimeLogRecord>(
      _runtimeLogs,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(
        uploadState: 'uploaded',
        uploadedAtIso: uploadedAtIso,
        uploadAttemptCount: item.uploadAttemptCount + 1,
      ),
    );
    await _persistRuntimeLogs();
  }

  @override
  Future<void> markRuntimeLogsRetryable(List<String> ids) async {
    _markUploaded<RuntimeLogRecord>(
      _runtimeLogs,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(
        uploadState: 'failed_retryable',
        uploadAttemptCount: item.uploadAttemptCount + 1,
      ),
    );
    await _persistRuntimeLogs();
  }

  @override
  Future<void> clearRuntimeLogs() async {
    _runtimeLogs.clear();
    await _persistRuntimeLogs();
  }

  @override
  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  }) async {
    final vitals = _filterVitals(wardId: wardId, deviceId: deviceId);
    final metrics = _filterMetrics(wardId: wardId, deviceId: deviceId);
    final locations = _filterLocations(wardId: wardId, deviceId: deviceId);
    final deviceStates =
        _filterDeviceStates(wardId: wardId, deviceId: deviceId);
    return LocalDatabaseSummary(
      vitalCount: vitals.length,
      metricCount: metrics.length,
      locationCount: locations.length,
      deviceStateCount: deviceStates.length,
      pendingVitalCount:
          vitals.where((item) => item.uploadState != 'uploaded').length,
      pendingMetricCount:
          metrics.where((item) => item.uploadState != 'uploaded').length,
      pendingLocationCount:
          locations.where((item) => item.uploadState != 'uploaded').length,
      pendingDeviceStateCount:
          deviceStates.where((item) => item.uploadState != 'uploaded').length,
      lastVital: vitals.isEmpty ? null : vitals.first,
      lastMetric: metrics.isEmpty ? null : metrics.first,
      lastLocation: locations.isEmpty ? null : locations.first,
      lastDeviceState: deviceStates.isEmpty ? null : deviceStates.first,
    );
  }

  @override
  Future<void> clearAll({
    String? wardId,
    String? deviceId,
  }) async {
    bool matchesScope(String itemWardId, String itemDeviceId) {
      return (wardId == null || wardId.isEmpty || itemWardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || itemDeviceId == deviceId);
    }

    _vitals.removeWhere((item) => matchesScope(item.wardId, item.deviceId));
    _metrics.removeWhere((item) => matchesScope(item.wardId, item.deviceId));
    _locations.removeWhere((item) => matchesScope(item.wardId, item.deviceId));
    _deviceStates.removeWhere(
      (item) => matchesScope(item.wardId, item.deviceId),
    );
    if ((wardId == null || wardId.isEmpty) &&
        (deviceId == null || deviceId.isEmpty)) {
      _runtimeLogs.clear();
    }

    await Future.wait(<Future<bool>>[
      _persistVitals(),
      _persistMetrics(),
      _persistLocations(),
      _persistDeviceStates(),
      _persistRuntimeLogs(),
    ]);
  }

  Iterable<DeviceVitalRecord> _filterVitals({
    String? wardId,
    String? deviceId,
  }) {
    return _vitals.where((item) {
      final wardOk = wardId == null || wardId.isEmpty || item.wardId == wardId;
      final deviceOk =
          deviceId == null || deviceId.isEmpty || item.deviceId == deviceId;
      return wardOk && deviceOk;
    });
  }

  Iterable<DeviceLocationRecord> _filterLocations({
    String? wardId,
    String? deviceId,
  }) {
    return _locations.where((item) {
      final wardOk = wardId == null || wardId.isEmpty || item.wardId == wardId;
      final deviceOk =
          deviceId == null || deviceId.isEmpty || item.deviceId == deviceId;
      return wardOk && deviceOk;
    });
  }

  Iterable<DeviceMetricRecord> _filterMetrics({
    String? wardId,
    String? deviceId,
  }) {
    return _metrics.where((item) {
      final wardOk = wardId == null || wardId.isEmpty || item.wardId == wardId;
      final deviceOk =
          deviceId == null || deviceId.isEmpty || item.deviceId == deviceId;
      return wardOk && deviceOk;
    });
  }

  Iterable<DeviceStateRecord> _filterDeviceStates({
    String? wardId,
    String? deviceId,
  }) {
    return _deviceStates.where((item) {
      final wardOk = wardId == null || wardId.isEmpty || item.wardId == wardId;
      final deviceOk =
          deviceId == null || deviceId.isEmpty || item.deviceId == deviceId;
      return wardOk && deviceOk;
    });
  }

  void _upsertRecord<T>(
    List<T> records,
    T next, {
    required String Function(T item) readId,
    int maxRecords = _maxRecordsPerBucket,
  }) {
    records.removeWhere((item) => readId(item) == readId(next));
    records.insert(0, next);
    if (records.length > maxRecords) {
      records.removeRange(maxRecords, records.length);
    }
  }

  List<T> _pendingOldestFirst<T>(
    Iterable<T> records, {
    required int limit,
    required String Function(T item) readIso,
  }) {
    final items = records
        .where((item) => _readUploadState(item) != 'uploaded')
        .toList(growable: true);
    items.sort((left, right) => readIso(left).compareTo(readIso(right)));
    return items.take(limit).toList(growable: false);
  }

  String _readUploadState(Object? item) {
    if (item is DeviceVitalRecord) {
      return item.uploadState;
    }
    if (item is DeviceMetricRecord) {
      return item.uploadState;
    }
    if (item is DeviceLocationRecord) {
      return item.uploadState;
    }
    if (item is DeviceStateRecord) {
      return item.uploadState;
    }
    if (item is RuntimeLogRecord) {
      return item.uploadState;
    }
    return '';
  }

  Map<String, int> _countByUploadState(Iterable<RuntimeLogRecord> records) {
    final counts = <String, int>{};
    for (final record in records) {
      final state = record.uploadState.trim().isEmpty
          ? 'queued'
          : record.uploadState.trim();
      counts[state] = (counts[state] ?? 0) + 1;
    }
    return counts;
  }

  void _markUploaded<T>(
    List<T> records,
    List<String> ids, {
    required String Function(T item) readId,
    required T Function(T item) update,
  }) {
    if (ids.isEmpty) {
      return;
    }
    final idSet = ids.toSet();
    for (var index = 0; index < records.length; index += 1) {
      final item = records[index];
      if (idSet.contains(readId(item))) {
        records[index] = update(item);
      }
    }
  }

  bool _isNewMeasuredRecord<T>(
    Iterable<T> records, {
    required String measuredAtIso,
    required String wardId,
    required String deviceId,
    required String sourceAdapterId,
    required String Function(T item) readMeasuredAtIso,
    required String Function(T item) readWardId,
    required String Function(T item) readDeviceId,
    required String Function(T item) readSourceAdapterId,
    String? metricKey,
    String Function(T item)? readMetricKey,
  }) {
    final nextMeasuredAt = DateTime.tryParse(measuredAtIso)?.toUtc();
    if (nextMeasuredAt == null) {
      return false;
    }

    DateTime? latestMeasuredAt;
    for (final item in records) {
      if (readWardId(item) != wardId ||
          readDeviceId(item) != deviceId ||
          readSourceAdapterId(item) != sourceAdapterId) {
        continue;
      }
      if (metricKey != null && readMetricKey?.call(item) != metricKey) {
        continue;
      }
      final measuredAt = DateTime.tryParse(readMeasuredAtIso(item))?.toUtc();
      if (measuredAt == null) {
        continue;
      }
      if (latestMeasuredAt == null || measuredAt.isAfter(latestMeasuredAt)) {
        latestMeasuredAt = measuredAt;
      }
    }
    return latestMeasuredAt == null || nextMeasuredAt.isAfter(latestMeasuredAt);
  }

  void _sortRecords<T>(
    List<T> records, {
    required String? Function(T item) readIso,
  }) {
    records.sort(
      (left, right) => _compareIsoDescending(
        readIso(left),
        readIso(right),
      ),
    );
  }

  int _compareIsoDescending(String? leftIso, String? rightIso) {
    final left = leftIso == null ? null : DateTime.tryParse(leftIso)?.toUtc();
    final right =
        rightIso == null ? null : DateTime.tryParse(rightIso)?.toUtc();
    if (left == null && right == null) {
      return 0;
    }
    if (left == null) {
      return 1;
    }
    if (right == null) {
      return -1;
    }
    return right.compareTo(left);
  }

  Future<bool> _persistVitals() => _persistRecords<DeviceVitalRecord>(
        key: _vitalsKey,
        records: _vitals,
        encode: (item) => item.toMap(),
      );

  Future<bool> _persistMetrics() => _persistRecords<DeviceMetricRecord>(
        key: _metricsKey,
        records: _metrics,
        encode: (item) => item.toMap(),
      );

  Future<bool> _persistLocations() => _persistRecords<DeviceLocationRecord>(
        key: _locationsKey,
        records: _locations,
        encode: (item) => item.toMap(),
      );

  Future<bool> _persistDeviceStates() => _persistRecords<DeviceStateRecord>(
        key: _deviceStatesKey,
        records: _deviceStates,
        encode: (item) => item.toMap(),
      );

  Future<bool> _persistRuntimeLogs() => _persistRecords<RuntimeLogRecord>(
        key: _runtimeLogsKey,
        records: _runtimeLogs,
        encode: (item) => item.toMap(),
      );

  Future<bool> _persistRecords<T>({
    required String key,
    required List<T> records,
    required Map<String, Object?> Function(T item) encode,
  }) {
    final encoded = records
        .map((item) => Map<String, Object?>.from(encode(item)))
        .toList(growable: false);
    return _prefs.setString(key, jsonEncode(encoded));
  }

  @override
  Future<void> dispose() async {}
}

List<T> _decodeRecordList<T>({
  required SharedPreferences prefs,
  required String key,
  required T Function(Map<String, Object?> map) decode,
}) {
  final raw = prefs.getString(key);
  if (raw == null || raw.isEmpty) {
    return <T>[];
  }

  final decoded = jsonDecode(raw);
  if (decoded is! List) {
    return <T>[];
  }

  return decoded
      .whereType<Map<dynamic, dynamic>>()
      .map(
        (item) => decode(item.cast<String, Object?>()),
      )
      .toList(growable: true);
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  final prefs = await SharedPreferences.getInstance();
  return _WebLocalDatabaseBackend(
    prefs: prefs,
    vitals: _decodeRecordList<DeviceVitalRecord>(
      prefs: prefs,
      key: _WebLocalDatabaseBackend._vitalsKey,
      decode: DeviceVitalRecord.fromMap,
    ),
    metrics: _decodeRecordList<DeviceMetricRecord>(
      prefs: prefs,
      key: _WebLocalDatabaseBackend._metricsKey,
      decode: DeviceMetricRecord.fromMap,
    ),
    locations: _decodeRecordList<DeviceLocationRecord>(
      prefs: prefs,
      key: _WebLocalDatabaseBackend._locationsKey,
      decode: DeviceLocationRecord.fromMap,
    ),
    deviceStates: _decodeRecordList<DeviceStateRecord>(
      prefs: prefs,
      key: _WebLocalDatabaseBackend._deviceStatesKey,
      decode: DeviceStateRecord.fromMap,
    ),
    runtimeLogs: _decodeRecordList<RuntimeLogRecord>(
      prefs: prefs,
      key: _WebLocalDatabaseBackend._runtimeLogsKey,
      decode: RuntimeLogRecord.fromMap,
    ),
  );
}
