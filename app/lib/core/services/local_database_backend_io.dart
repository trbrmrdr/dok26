import 'dart:developer' as developer;

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/local_records.dart';
import 'local_database_backend.dart';

void _bootLog(String message) {
  developer.log(message, name: 'WatchGuardBoot');
  // ignore: avoid_print
  print('WG_BOOT $message');
}

class _SqliteLocalDatabaseBackend implements LocalDatabaseBackend {
  _SqliteLocalDatabaseBackend(this._db);

  final Database _db;

  @override
  Future<bool> insertLocation(DeviceLocationRecord record) async {
    final isNew = await _isNewMeasuredRecord(
      table: 'location_samples',
      timeColumn: 'measured_at_iso',
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
    );
    if (!isNew) {
      return false;
    }
    await _db.insert(
      'location_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  @override
  Future<bool> insertMetric(DeviceMetricRecord record) async {
    final isNew = await _isNewMeasuredRecord(
      table: 'metric_samples',
      timeColumn: 'measured_at_iso',
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
      metricKey: record.metricKey,
    );
    if (!isNew) {
      return false;
    }
    await _db.insert(
      'metric_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  @override
  Future<bool> insertDeviceState(DeviceStateRecord record) async {
    await _db.insert(
      'device_state_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  @override
  Future<bool> insertRuntimeLog(RuntimeLogRecord record) async {
    await _db.insert(
      'runtime_log_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
  }

  @override
  Future<bool> insertVital(DeviceVitalRecord record) async {
    final isNew = await _isNewMeasuredRecord(
      table: 'vital_samples',
      timeColumn: 'measured_at_iso',
      measuredAtIso: record.measuredAtIso,
      wardId: record.wardId,
      deviceId: record.deviceId,
      sourceAdapterId: record.sourceAdapterId,
    );
    if (!isNew) {
      return false;
    }
    await _db.insert(
      'vital_samples',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return true;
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
  Future<List<DeviceMetricRecord>> loadRecentMetrics({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    final rows = await _db.query(
      'metric_samples',
      where: _whereSql(wardId: wardId, deviceId: deviceId),
      whereArgs: _whereArgs(wardId: wardId, deviceId: deviceId),
      orderBy: 'measured_at_iso DESC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceMetricRecord.fromMap(item))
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
  Future<List<RuntimeLogRecord>> loadRecentRuntimeLogs({
    int limit = 100,
  }) async {
    final rows = await _db.query(
      'runtime_log_samples',
      orderBy: 'recorded_at_iso DESC',
      limit: limit,
    );
    return rows
        .map((item) => RuntimeLogRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceVitalRecord>> loadPendingVitals({int limit = 30}) async {
    final rows = await _db.query(
      'vital_samples',
      where: 'upload_state != ?',
      whereArgs: const <Object?>['uploaded'],
      orderBy: 'measured_at_iso ASC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceVitalRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceMetricRecord>> loadPendingMetrics({int limit = 30}) async {
    final rows = await _db.query(
      'metric_samples',
      where: 'upload_state != ?',
      whereArgs: const <Object?>['uploaded'],
      orderBy: 'measured_at_iso ASC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceMetricRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceLocationRecord>> loadPendingLocations({
    int limit = 30,
  }) async {
    final rows = await _db.query(
      'location_samples',
      where: 'upload_state != ?',
      whereArgs: const <Object?>['uploaded'],
      orderBy: 'measured_at_iso ASC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceLocationRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<DeviceStateRecord>> loadPendingDeviceStates({
    int limit = 30,
  }) async {
    final rows = await _db.query(
      'device_state_samples',
      where: 'upload_state != ?',
      whereArgs: const <Object?>['uploaded'],
      orderBy: 'recorded_at_iso ASC',
      limit: limit,
    );
    return rows
        .map((item) => DeviceStateRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<List<RuntimeLogRecord>> loadPendingRuntimeLogs({
    int limit = 30,
  }) async {
    final rows = await _db.query(
      'runtime_log_samples',
      where: 'upload_state != ?',
      whereArgs: const <Object?>['uploaded'],
      orderBy: 'recorded_at_iso ASC',
      limit: limit,
    );
    return rows
        .map((item) => RuntimeLogRecord.fromMap(item))
        .toList(growable: false);
  }

  @override
  Future<Map<String, int>> countRuntimeLogsByUploadState() async {
    final rows = await _db.rawQuery(
      '''
      SELECT upload_state, COUNT(*) AS count
      FROM runtime_log_samples
      GROUP BY upload_state
      ''',
    );
    return <String, int>{
      for (final row in rows)
        (row['upload_state'] as String? ?? 'queued'):
            (row['count'] as int?) ?? 0,
    };
  }

  @override
  Future<void> markVitalsUploaded(List<String> ids) {
    return _markUploaded(table: 'vital_samples', ids: ids);
  }

  @override
  Future<void> markMetricsUploaded(List<String> ids) {
    return _markUploaded(table: 'metric_samples', ids: ids);
  }

  @override
  Future<void> markLocationsUploaded(List<String> ids) {
    return _markUploaded(table: 'location_samples', ids: ids);
  }

  @override
  Future<void> markDeviceStatesUploaded(List<String> ids) {
    return _markUploaded(table: 'device_state_samples', ids: ids);
  }

  @override
  Future<void> markRuntimeLogsUploaded(
    List<String> ids, {
    required String uploadedAtIso,
  }) {
    return _markRuntimeLogsUploaded(ids: ids, uploadedAtIso: uploadedAtIso);
  }

  @override
  Future<void> markRuntimeLogsRetryable(List<String> ids) {
    return _markRuntimeLogsRetryable(ids: ids);
  }

  @override
  Future<void> clearRuntimeLogs() {
    return _db.delete('runtime_log_samples');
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
    final metricCount = await _countRows(
      table: 'metric_samples',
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
    final pendingMetricCount = await _countRows(
      table: 'metric_samples',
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
    final lastMetric = (await loadRecentMetrics(
      wardId: wardId,
      deviceId: deviceId,
      limit: 1,
    ))
        .cast<DeviceMetricRecord?>()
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
      metricCount: metricCount,
      locationCount: locationCount,
      deviceStateCount: deviceStateCount,
      pendingVitalCount: pendingVitalCount,
      pendingMetricCount: pendingMetricCount,
      pendingLocationCount: pendingLocationCount,
      pendingDeviceStateCount: pendingDeviceStateCount,
      lastVital: lastVital,
      lastMetric: lastMetric,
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
      'metric_samples',
      where: whereSql,
      whereArgs: whereArgs,
    );
    await _db.delete(
      'device_state_samples',
      where: whereSql,
      whereArgs: whereArgs,
    );
    if ((wardId == null || wardId.isEmpty) &&
        (deviceId == null || deviceId.isEmpty)) {
      await _db.delete('runtime_log_samples');
    }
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

  Future<void> _markUploaded({
    required String table,
    required List<String> ids,
  }) async {
    if (ids.isEmpty) {
      return;
    }
    final placeholders = List<String>.filled(ids.length, '?').join(', ');
    await _db.rawUpdate(
      'UPDATE $table SET upload_state = ? WHERE id IN ($placeholders)',
      <Object?>['uploaded', ...ids],
    );
  }

  Future<void> _markRuntimeLogsUploaded({
    required List<String> ids,
    required String uploadedAtIso,
  }) async {
    if (ids.isEmpty) {
      return;
    }
    final placeholders = List<String>.filled(ids.length, '?').join(', ');
    await _db.rawUpdate(
      '''
      UPDATE runtime_log_samples
      SET upload_state = ?,
          uploaded_at_iso = ?,
          upload_attempt_count = upload_attempt_count + 1
      WHERE id IN ($placeholders)
      ''',
      <Object?>['uploaded', uploadedAtIso, ...ids],
    );
  }

  Future<void> _markRuntimeLogsRetryable({
    required List<String> ids,
  }) async {
    if (ids.isEmpty) {
      return;
    }
    final placeholders = List<String>.filled(ids.length, '?').join(', ');
    await _db.rawUpdate(
      '''
      UPDATE runtime_log_samples
      SET upload_state = ?,
          upload_attempt_count = upload_attempt_count + 1
      WHERE id IN ($placeholders)
      ''',
      <Object?>['failed_retryable', ...ids],
    );
  }

  Future<bool> _isNewMeasuredRecord({
    required String table,
    required String timeColumn,
    required String measuredAtIso,
    required String wardId,
    required String deviceId,
    required String sourceAdapterId,
    String? metricKey,
  }) async {
    final nextMeasuredAt = DateTime.tryParse(measuredAtIso)?.toUtc();
    if (nextMeasuredAt == null) {
      return false;
    }

    final whereParts = <String>[
      'ward_id = ?',
      'device_id = ?',
      'source_adapter_id = ?',
    ];
    final whereArgs = <Object?>[
      wardId,
      deviceId,
      sourceAdapterId,
    ];
    if (metricKey != null) {
      whereParts.add('metric_key = ?');
      whereArgs.add(metricKey);
    }

    final rows = await _db.query(
      table,
      columns: <String>[timeColumn],
      where: whereParts.join(' AND '),
      whereArgs: whereArgs,
      orderBy: '$timeColumn DESC',
      limit: 1,
    );
    if (rows.isEmpty) {
      return true;
    }

    final latestRaw = rows.first[timeColumn] as String?;
    final latestMeasuredAt = DateTime.tryParse(latestRaw ?? '')?.toUtc();
    if (latestMeasuredAt == null) {
      return true;
    }
    return nextMeasuredAt.isAfter(latestMeasuredAt);
  }
}

Future<LocalDatabaseBackend> createLocalDatabaseBackendImpl() async {
  _bootLog('db: getDatabasesPath start');
  final databasesPath = await getDatabasesPath();
  _bootLog('db: getDatabasesPath complete');
  final dbPath = p.join(databasesPath, 'watch_guard_local.db');
  _bootLog('db: openDatabase start path=$dbPath');
  final db = await openDatabase(
    dbPath,
    version: 6,
    onCreate: (db, version) async {
      _bootLog('db: onCreate version=$version');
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
            source_package_name TEXT NOT NULL DEFAULT '',
            source_label TEXT NOT NULL DEFAULT '',
            source_app_version TEXT NOT NULL DEFAULT '',
            source_app_package_name TEXT NOT NULL DEFAULT '',
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute('''
          CREATE TABLE metric_samples (
            id TEXT PRIMARY KEY,
            ward_id TEXT NOT NULL,
            device_id TEXT NOT NULL,
            source_adapter_id TEXT NOT NULL,
            metric_key TEXT NOT NULL,
            unit TEXT NOT NULL,
            measured_at_iso TEXT NOT NULL,
            received_at_iso TEXT NOT NULL,
            value_int INTEGER,
            value_double REAL,
            window_start_iso TEXT,
            window_end_iso TEXT,
            source_package_name TEXT NOT NULL DEFAULT '',
            source_label TEXT NOT NULL DEFAULT '',
            source_app_version TEXT NOT NULL DEFAULT '',
            source_app_package_name TEXT NOT NULL DEFAULT '',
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
            source_app_version TEXT NOT NULL DEFAULT '',
            source_app_package_name TEXT NOT NULL DEFAULT '',
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute(
        'CREATE INDEX idx_vital_samples_time ON vital_samples(measured_at_iso DESC)',
      );
      await db.execute(
        'CREATE INDEX idx_metric_samples_time ON metric_samples(measured_at_iso DESC)',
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
            source_app_version TEXT NOT NULL DEFAULT '',
            source_app_package_name TEXT NOT NULL DEFAULT '',
            upload_state TEXT NOT NULL
          )
        ''');
      await db.execute(
        'CREATE INDEX idx_device_state_samples_time ON device_state_samples(recorded_at_iso DESC)',
      );
      await _ensureRuntimeLogSchema(db);
    },
    onUpgrade: (db, oldVersion, newVersion) async {
      _bootLog('db: onUpgrade $oldVersion -> $newVersion');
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
      if (oldVersion < 3) {
        await _ensureColumn(
          db,
          tableName: 'vital_samples',
          columnName: 'source_package_name',
          definition: "TEXT NOT NULL DEFAULT ''",
        );
        await _ensureColumn(
          db,
          tableName: 'vital_samples',
          columnName: 'source_label',
          definition: "TEXT NOT NULL DEFAULT ''",
        );
      }
      if (oldVersion < 4) {
        await _ensureColumn(
          db,
          tableName: 'vital_samples',
          columnName: 'source_package_name',
          definition: "TEXT NOT NULL DEFAULT ''",
        );
        await _ensureColumn(
          db,
          tableName: 'vital_samples',
          columnName: 'source_label',
          definition: "TEXT NOT NULL DEFAULT ''",
        );
        await db.execute('''
            CREATE TABLE IF NOT EXISTS metric_samples (
              id TEXT PRIMARY KEY,
              ward_id TEXT NOT NULL,
              device_id TEXT NOT NULL,
              source_adapter_id TEXT NOT NULL,
              metric_key TEXT NOT NULL,
              unit TEXT NOT NULL,
              measured_at_iso TEXT NOT NULL,
              received_at_iso TEXT NOT NULL,
              value_int INTEGER,
              value_double REAL,
              window_start_iso TEXT,
              window_end_iso TEXT,
              source_package_name TEXT NOT NULL DEFAULT '',
              source_label TEXT NOT NULL DEFAULT '',
              source_app_version TEXT NOT NULL DEFAULT '',
              source_app_package_name TEXT NOT NULL DEFAULT '',
              upload_state TEXT NOT NULL
            )
          ''');
        await db.execute(
          'CREATE INDEX IF NOT EXISTS idx_metric_samples_time ON metric_samples(measured_at_iso DESC)',
        );
      }
      if (oldVersion < 5) {
        await _ensureRuntimeLogSchema(db);
      }
      if (oldVersion < 6) {
        await _ensureSourceAppColumns(db);
      }
    },
  );
  _bootLog('db: openDatabase complete');
  return _SqliteLocalDatabaseBackend(db);
}

Future<void> _ensureColumn(
  Database db, {
  required String tableName,
  required String columnName,
  required String definition,
}) async {
  final rows = await db.rawQuery('PRAGMA table_info($tableName)');
  final exists = rows.any((row) => row['name'] == columnName);
  if (!exists) {
    await db.execute(
      'ALTER TABLE $tableName ADD COLUMN $columnName $definition',
    );
  }
}

Future<void> _ensureSourceAppColumns(Database db) async {
  for (final tableName in <String>[
    'vital_samples',
    'metric_samples',
    'location_samples',
    'device_state_samples',
    'runtime_log_samples',
  ]) {
    await _ensureColumn(
      db,
      tableName: tableName,
      columnName: 'source_app_version',
      definition: "TEXT NOT NULL DEFAULT ''",
    );
    await _ensureColumn(
      db,
      tableName: tableName,
      columnName: 'source_app_package_name',
      definition: "TEXT NOT NULL DEFAULT ''",
    );
  }
}

Future<void> _ensureRuntimeLogSchema(Database db) async {
  await db.execute('''
      CREATE TABLE IF NOT EXISTS runtime_log_samples (
        id TEXT PRIMARY KEY,
        recorded_at_iso TEXT NOT NULL,
        created_at_iso TEXT NOT NULL,
        scope TEXT NOT NULL,
        level TEXT NOT NULL,
        message TEXT NOT NULL,
        tags_json TEXT NOT NULL DEFAULT '[]',
        context_json TEXT NOT NULL DEFAULT '{}',
        upload_state TEXT NOT NULL DEFAULT 'queued',
        uploaded_at_iso TEXT,
        upload_attempt_count INTEGER NOT NULL DEFAULT 0,
        source_app_version TEXT NOT NULL DEFAULT '',
        source_app_package_name TEXT NOT NULL DEFAULT ''
      )
    ''');
  await _ensureSourceAppColumns(db);
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_runtime_log_samples_time ON runtime_log_samples(recorded_at_iso DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_runtime_log_samples_upload ON runtime_log_samples(upload_state, recorded_at_iso ASC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_runtime_log_samples_scope ON runtime_log_samples(scope, recorded_at_iso DESC)',
  );
  await db.execute(
    'CREATE INDEX IF NOT EXISTS idx_runtime_log_samples_level ON runtime_log_samples(level, recorded_at_iso DESC)',
  );
}

extension<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
