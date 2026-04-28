import '../models/local_records.dart';
import 'local_database_backend_memory.dart'
    if (dart.library.io) 'local_database_backend_io.dart'
    if (dart.library.html) 'local_database_backend_web.dart';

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

  Future<List<DeviceVitalRecord>> loadPendingVitals({
    int limit = 30,
  });

  Future<List<DeviceMetricRecord>> loadPendingMetrics({
    int limit = 30,
  });

  Future<List<DeviceLocationRecord>> loadPendingLocations({
    int limit = 30,
  });

  Future<List<DeviceStateRecord>> loadPendingDeviceStates({
    int limit = 30,
  });

  Future<void> markVitalsUploaded(List<String> ids);

  Future<void> markMetricsUploaded(List<String> ids);

  Future<void> markLocationsUploaded(List<String> ids);

  Future<void> markDeviceStatesUploaded(List<String> ids);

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
