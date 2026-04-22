import '../models/local_records.dart';
import 'local_database_backend.dart';

class _WebLocalDatabaseBackend implements LocalDatabaseBackend {
  final List<DeviceVitalRecord> _vitals = <DeviceVitalRecord>[];
  final List<DeviceLocationRecord> _locations = <DeviceLocationRecord>[];
  final List<DeviceStateRecord> _deviceStates = <DeviceStateRecord>[];

  @override
  Future<void> insertLocation(DeviceLocationRecord record) async {
    _locations.removeWhere((item) => item.id == record.id);
    _locations.insert(0, record);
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
    return _locations
        .where(
          (item) =>
              (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
              (deviceId == null ||
                  deviceId.isEmpty ||
                  item.deviceId == deviceId),
        )
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DeviceStateRecord>> loadRecentDeviceStates({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _deviceStates
        .where(
          (item) =>
              (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
              (deviceId == null ||
                  deviceId.isEmpty ||
                  item.deviceId == deviceId),
        )
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    return _vitals
        .where(
          (item) =>
              (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
              (deviceId == null ||
                  deviceId.isEmpty ||
                  item.deviceId == deviceId),
        )
        .take(limit)
        .toList(growable: false);
  }

  @override
  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  }) async {
    final vitals = await loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: _vitals.length,
    );
    final locations = await loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: _locations.length,
    );
    final deviceStates = await loadRecentDeviceStates(
      wardId: wardId,
      deviceId: deviceId,
      limit: _deviceStates.length,
    );
    return LocalDatabaseSummary(
      vitalCount: vitals.length,
      locationCount: locations.length,
      deviceStateCount: deviceStates.length,
      pendingVitalCount:
          vitals.where((item) => item.uploadState != 'uploaded').length,
      pendingLocationCount:
          locations.where((item) => item.uploadState != 'uploaded').length,
      pendingDeviceStateCount:
          deviceStates.where((item) => item.uploadState != 'uploaded').length,
      lastVital: vitals.isEmpty ? null : vitals.first,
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
    _deviceStates.removeWhere(
      (item) =>
          (wardId == null || wardId.isEmpty || item.wardId == wardId) &&
          (deviceId == null || deviceId.isEmpty || item.deviceId == deviceId),
    );
  }

  @override
  Future<void> dispose() async {}
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  return _WebLocalDatabaseBackend();
}
