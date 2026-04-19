import '../models/local_records.dart';
import 'local_database_backend.dart';

class LocalDatabaseService {
  LocalDatabaseService._(this._backend);

  final LocalDatabaseBackend _backend;

  static Future<LocalDatabaseService> create() async {
    final backend = await createLocalDatabaseBackend();
    return LocalDatabaseService._(backend);
  }

  Future<void> insertVital(DeviceVitalRecord record) {
    return _backend.insertVital(record);
  }

  Future<void> insertLocation(DeviceLocationRecord record) {
    return _backend.insertLocation(record);
  }

  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return _backend.loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  Future<List<DeviceLocationRecord>> loadRecentLocations({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return _backend.loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  }) {
    return _backend.loadSummary(
      wardId: wardId,
      deviceId: deviceId,
    );
  }

  Future<void> dispose() => _backend.dispose();
}
