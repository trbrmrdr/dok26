import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/local_records.dart';
import 'local_database_backend.dart';

class _SqliteLocalDatabaseBackend implements LocalDatabaseBackend {
  _SqliteLocalDatabaseBackend(this._db);

  final Database _db;

  @override
  Future<void> insertLocation(DeviceLocationRecord record) async {
    await _db.insert(
      'location_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> insertDeviceState(DeviceStateRecord record) async {
    await _db.insert(
      'device_state_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<void> insertVital(DeviceVitalRecord record) async {
    await _db.insert(
      'vital_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<List<DeviceLocationRecord>> loadRecentLocations({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    final rows = await _db.query(
      'location_samples',
      where: _whereSql(wardId: wardId, deviceId: deviceId),
      whereArgs: _whereArgs(wardId: wardId, deviceId: deviceId),
      orderBy: 'measured_at_iso DESC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceLocationRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceStateRecord>> loadRecentDeviceStates({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    final rows = await _db.query(
      'device_state_samples',
      where: _whereSql(wardId: wardId, deviceId: deviceId),
      whereArgs: _whereArgs(wardId: wardId, deviceId: deviceId),
      orderBy: 'recorded_at_iso DESC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceStateRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceVitalRecord>> loadRecentVitals({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    final rows = await _db.query(
      'vital_samples',
      where: _whereSql(wardId: wardId, deviceId: deviceId),
      whereArgs: _whereArgs(wardId: wardId, deviceId: deviceId),
      orderBy: 'measured_at_iso DESC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceVitalRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<LocalDatabaseSummary> loadSummary({
    String? wardId,
    String? deviceId,
  }) async {
    final whereSql = _whereSql(wardId: wardId, deviceId: deviceId);
    final whereArgs = _whereArgs(wardId: wardId, deviceId: deviceId);
    final vitalCount = await _countRows(
      table: 'vital_samples',
      whereSql: whereSql,
      whereArgs: whereArgs,
    );
    final locationCount = await _countRows(
      table: 'location_samples',
      whereSql: whereSql,
      whereArgs: whereArgs,
    );
    final deviceStateCount = await _countRows(
      table: 'device_state_samples',
      whereSql: whereSql,
      whereArgs: whereArgs,
    );
    final pendingVitalCount = await _countRows(
      table: 'vital_samples',
      whereSql: _appendUploadWhere(whereSql),
      whereArgs: <Object?>[...whereArgs, 'uploaded'],
    );
    final pendingLocationCount = await _countRows(
      table: 'location_samples',
      whereSql: _appendUploadWhere(whereSql),
      whereArgs: <Object?>[...whereArgs, 'uploaded'],
    );
    final pendingDeviceStateCount = await _countRows(
      table: 'device_state_samples',
      whereSql: _appendUploadWhere(whereSql),
      whereArgs: <Object?>[...whereArgs, 'uploaded'],
    );

    final lastVital = (await loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: 1,
    ))
        .cast<DeviceVitalRecord?>()
        .firstOrNull;
    final lastLocation = (await loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: 1,
    ))
        .cast<DeviceLocationRecord?>()
        .firstOrNull;
    final lastDeviceState = (await loadRecentDeviceStates(
      wardId: wardId,
      deviceId: deviceId,
      limit: 1,
    ))
        .cast<DeviceStateRecord?>()
        .firstOrNull;

    return LocalDatabaseSummary(
      vitalCount: vitalCount,
      locationCount: locationCount,
      deviceStateCount: deviceStateCount,
      pendingVitalCount: pendingVitalCount,
      pendingLocationCount: pendingLocationCount,
      pendingDeviceStateCount: pendingDeviceStateCount,
      lastVital: lastVital,
      lastLocation: lastLocation,
      lastDeviceState: lastDeviceState,
    );
  }

  @override
  Future<void> clearAll({
    String? wardId,
    String? deviceId,
  }) async {
    final whereSql = _whereSql(wardId: wardId, deviceId: deviceId);
    final whereArgs = _whereArgs(wardId: wardId, deviceId: deviceId);
    await _db.delete(
      'vital_samples',
      where: whereSql,
      whereArgs: whereArgs,
    );
    await _db.delete(
      'location_samples',
      where: whereSql,
      whereArgs: whereArgs,
    );
    await _db.delete(
      'device_state_samples',
      where: whereSql,
      whereArgs: whereArgs,
    );
  }

  @override
  Future<void> dispose() async {
    await _db.close();
  }

  String? _whereSql({
    String? wardId,
    String? deviceId,
  }) {
    final parts = <String>[];
    if (wardId != null && wardId.isNotEmpty) {
      parts.add('ward_id = ?');
    }
    if (deviceId != null && deviceId.isNotEmpty) {
      parts.add('device_id = ?');
    }
    return parts.isEmpty ? null : parts.join(' AND ');
  }

  List<Object?> _whereArgs({
    String? wardId,
    String? deviceId,
  }) {
    final args = <Object?>[];
    if (wardId != null && wardId.isNotEmpty) {
      args.add(wardId);
    }
    if (deviceId != null && deviceId.isNotEmpty) {
      args.add(deviceId);
    }
    return args;
  }

  String _appendUploadWhere(String? baseWhere) {
    if (baseWhere == null || baseWhere.isEmpty) {
      return 'WHERE upload_state != ?';
    }
    return 'WHERE $baseWhere AND upload_state != ?';
  }

  Future<int> _countRows({
    required String table,
    required String? whereSql,
    required List<Object?> whereArgs,
  }) async {
    final clause = whereSql == null || whereSql.isEmpty
        ? ''
        : (whereSql.trimLeft().startsWith('WHERE ')
            ? whereSql
            : 'WHERE $whereSql');
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS total FROM $table $clause',
      whereArgs,
    );
    final first = rows.isEmpty ? null : rows.first['total'];
    return (first as num?)?.toInt() ?? 0;
  }
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  final databasesPath = await getDatabasesPath();
  final dbPath = p.join(databasesPath, 'watch_guard_local.db');
  final db = await openDatabase(
    dbPath,
    version: 2,
    onCreate: (db, version) async {
      await db.execute('''
          CREATE TABLE vital_samples (
            id TEXT PRIMARY KEY,
            ward_id TEXT NOT NULL,
            device_id TEXT NOT NULL,
            source_adapter_id TEXT NOT NULL,
            measured_at_iso TEXT NOT NULL,
            received_at_iso TEXT NOT NULL,
            pulse INTEGER NOT NULL,
            spo2 INTEGER NOT NULL,
            battery_pct INTEGER NOT NULL,
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute('''
          CREATE TABLE location_samples (
            id TEXT PRIMARY KEY,
            ward_id TEXT NOT NULL,
            device_id TEXT NOT NULL,
            source_adapter_id TEXT NOT NULL,
            measured_at_iso TEXT NOT NULL,
            received_at_iso TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            accuracy_m REAL NOT NULL,
            provider TEXT NOT NULL,
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute(
        'CREATE INDEX idx_vital_samples_time ON vital_samples(measured_at_iso DESC)',
      );
      await db.execute(
        'CREATE INDEX idx_location_samples_time ON location_samples(measured_at_iso DESC)',
      );
      await db.execute('''
          CREATE TABLE device_state_samples (
            id TEXT PRIMARY KEY,
            ward_id TEXT NOT NULL,
            device_id TEXT NOT NULL,
            source_adapter_id TEXT NOT NULL,
            recorded_at_iso TEXT NOT NULL,
            received_at_iso TEXT NOT NULL,
            is_connected INTEGER NOT NULL,
            battery_pct INTEGER,
            sync_state TEXT NOT NULL,
            status_text TEXT NOT NULL,
            gatt_service_count INTEGER NOT NULL,
            gatt_characteristic_count INTEGER NOT NULL,
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute(
        'CREATE INDEX idx_device_state_samples_time ON device_state_samples(recorded_at_iso DESC)',
      );
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      if (oldVersion < 2) {
        await db.execute('''
            CREATE TABLE IF NOT EXISTS device_state_samples (
              id TEXT PRIMARY KEY,
              ward_id TEXT NOT NULL,
              device_id TEXT NOT NULL,
              source_adapter_id TEXT NOT NULL,
              recorded_at_iso TEXT NOT NULL,
              received_at_iso TEXT NOT NULL,
              is_connected INTEGER NOT NULL,
              battery_pct INTEGER,
              sync_state TEXT NOT NULL,
              status_text TEXT NOT NULL,
              gatt_service_count INTEGER NOT NULL,
              gatt_characteristic_count INTEGER NOT NULL,
              upload_state TEXT NOT NULL
            )
          ''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_device_state_samples_time ON device_state_samples(recorded_at_iso DESC)',
        );
      }
    },
  );
  return _SqliteLocalDatabaseBackend(db);
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
