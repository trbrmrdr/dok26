import '../models/local_records.dart';
import 'local_database_backend_stub.dart'
    if (dart.library.io) 'local_database_backend_io.dart'
    if (dart.library.html) 'local_database_backend_web.dart';

abstract class LocalDatabaseBackend {
  Future<void> insertVital(DeviceVitalRecord record);

  Future<void> insertLocation(DeviceLocationRecord record);

  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<List<DeviceLocationRecord>> loadRecentLocations({
    String? wardId,
    String? deviceId,
    int limit = 24,
  });

  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  });

  Future<void> dispose();
}

Future<LocalDatabaseBackend> createLocalDatabaseBackend() =>
    createLocalDatabaseBackendImpl();
