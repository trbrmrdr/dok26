import '../models/local_records.dart';
import 'local_database_backend.dart';

class _MemoryLocalDatabaseBackend implements LocalDatabaseBackend {
  final List<DeviceVitalRecord> _vitals = <DeviceVitalRecord>[];
  final List<DeviceMetricRecord> _metrics = <DeviceMetricRecord>[];
  final List<DeviceLocationRecord> _locations = <DeviceLocationRecord>[];
  final List<DeviceStateRecord> _deviceStates = <DeviceStateRecord>[];

  @override
  Future<void> insertLocation(DeviceLocationRecord record) async {
    _locations.removeWhere((item) => item.id == record.id);
    _locations.insert(0, record);
  }

  @override
  Future<void> insertMetric(DeviceMetricRecord record) async {
    _metrics.removeWhere((item) => item.id == record.id);
    _metrics.insert(0, record);
  }

  @override
  Future<void> insertDeviceState(DeviceStateRecord record) async {
    _deviceStates.removeWhere((item) => item.id == record.id);
    _deviceStates.insert(0, record);
  }

  @override
  Future<void> insertVital(DeviceVitalRecord record) async {
    _vitals.removeWhere((item) => item.id == record.id);
    _vitals.insert(0, record);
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

  @override
  Future<void> dispose() async {}
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  return _MemoryLocalDatabaseBackend();
}
