import '../models/local_records.dart';
import 'local_database_backend_memory.dart'
    if (dart.library.io) 'local_database_backend_io.dart'
    if (dart.library.html) 'local_database_backend_memory.dart';

abstract class LocalDatabaseBackend {
  Future<void> insertVital(DeviceVitalRecord record);

  Future<void> insertMetric(DeviceMetricRecord record);

  Future<void> insertLocation(DeviceLocationRecord record);

  Future<void> insertDeviceState(DeviceStateRecord record);

  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<List<DeviceMetricRecord>> loadRecentMetrics({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<List<DeviceLocationRecord>> loadRecentLocations({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<List<DeviceStateRecord>> loadRecentDeviceStates({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  });

  Future<void> clearAll({
    String? wardId,
    String? deviceId,
  });

  Future<void> dispose();
}

Future<LocalDatabaseBackend> createLocalDatabaseBackend() =>
    createLocalDatabaseBackendImpl();
