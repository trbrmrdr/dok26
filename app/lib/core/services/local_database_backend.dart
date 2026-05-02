import '../models/local_records.dart';
import 'local_database_backend_memory.dart'
    if (dart.library.io) 'local_database_backend_io.dart'
    if (dart.library.html) 'local_database_backend_web.dart';

abstract class LocalDatabaseBackend {
  Future<bool> insertVital(DeviceVitalRecord record);

  Future<bool> insertMetric(DeviceMetricRecord record);

  Future<bool> insertLocation(DeviceLocationRecord record);

  Future<bool> insertDeviceState(DeviceStateRecord record);

  Future<bool> insertRuntimeLog(RuntimeLogRecord record);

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

  Future<List<RuntimeLogRecord>> loadRecentRuntimeLogs({
    int limit = 100,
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

  Future<List<RuntimeLogRecord>> loadPendingRuntimeLogs({
    int limit = 30,
  });

  Future<Map<String, int>> countRuntimeLogsByUploadState();

  Future<void> markVitalsUploaded(List<String> ids);

  Future<void> markMetricsUploaded(List<String> ids);

  Future<void> markLocationsUploaded(List<String> ids);

  Future<void> markDeviceStatesUploaded(List<String> ids);

  Future<void> markRuntimeLogsUploaded(
    List<String> ids, {
    required String uploadedAtIso,
  });

  Future<void> markRuntimeLogsRetryable(List<String> ids);

  Future<void> clearRuntimeLogs();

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
