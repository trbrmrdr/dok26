import '../models/local_records.dart';
import 'local_database_backend.dart';

class _MemoryLocalDatabaseBackend implements LocalDatabaseBackend {
  final List<DeviceVitalRecord> _vitals = <DeviceVitalRecord>[];
  final List<DeviceMetricRecord> _metrics = <DeviceMetricRecord>[];
  final List<DeviceLocationRecord> _locations = <DeviceLocationRecord>[];
  final List<DeviceStateRecord> _deviceStates = <DeviceStateRecord>[];
  final List<RuntimeLogRecord> _runtimeLogs = <RuntimeLogRecord>[];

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
    _locations.removeWhere((item) => item.id == record.id);
    _locations.insert(0, record);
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
    _metrics.removeWhere((item) => item.id == record.id);
    _metrics.insert(0, record);
    return true;
  }

  @override
  Future<bool> insertDeviceState(DeviceStateRecord record) async {
    _deviceStates.removeWhere((item) => item.id == record.id);
    _deviceStates.insert(0, record);
    return true;
  }

  @override
  Future<bool> insertRuntimeLog(RuntimeLogRecord record) async {
    _runtimeLogs.removeWhere((item) => item.id == record.id);
    _runtimeLogs.insert(0, record);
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
    _vitals.removeWhere((item) => item.id == record.id);
    _vitals.insert(0, record);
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
    final items = _runtimeLogs.toList(growable: true);
    items.sort(
      (left, right) => right.recordedAtIso.compareTo(left.recordedAtIso),
    );
    return items.take(limit).toList(growable: false);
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
  }

  @override
  Future<void> markMetricsUploaded(List<String> ids) async {
    _markUploaded<DeviceMetricRecord>(
      _metrics,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
  }

  @override
  Future<void> markLocationsUploaded(List<String> ids) async {
    _markUploaded<DeviceLocationRecord>(
      _locations,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
  }

  @override
  Future<void> markDeviceStatesUploaded(List<String> ids) async {
    _markUploaded<DeviceStateRecord>(
      _deviceStates,
      ids,
      readId: (item) => item.id,
      update: (item) => item.copyWith(uploadState: 'uploaded'),
    );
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
  }

  @override
  Future<void> clearRuntimeLogs() async {
    _runtimeLogs.clear();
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
    _vitals.removeWhere(
      (item) =>
          (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || item.deviceId == deviceId),
    );
    _locations.removeWhere(
      (item) =>
          (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || item.deviceId == deviceId),
    );
    _metrics.removeWhere(
      (item) =>
          (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || item.deviceId == deviceId),
    );
    _deviceStates.removeWhere(
      (item) =>
          (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || item.deviceId == deviceId),
    );
    if ((wardId == null || wardId.isEmpty) &&
        (deviceId == null || deviceId.isEmpty)) {
      _runtimeLogs.clear();
    }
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

  @override
  Future<void> dispose() async {}
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  return _MemoryLocalDatabaseBackend();
}
