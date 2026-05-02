import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/local_records.dart';
import 'package:watch_guard_flutter/core/services/local_database_backend_memory.dart';

void main() {
  test('local database ignores stale vital samples for the same source',
      () async {
    final database = await createLocalDatabaseBackendImpl();

    final inserted = await database.insertVital(
      _vital(
        id: 'newer',
        measuredAtIso: '2026-04-30T00:02:00.000Z',
        pulse: 82,
      ),
    );
    final staleInserted = await database.insertVital(
      _vital(
        id: 'older-different-id',
        measuredAtIso: '2026-04-30T00:01:00.000Z',
        pulse: 90,
      ),
    );

    final rows = await database.loadRecentVitals(
      wardId: 'ward-1',
      deviceId: 'device-1',
    );

    expect(inserted, isTrue);
    expect(staleInserted, isFalse);
    expect(rows, hasLength(1));
    expect(rows.single.id, 'newer');
    expect(rows.single.pulse, 82);

    await database.dispose();
  });

  test('local database ignores stale metric samples per metric key', () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertMetric(
      _metric(
        id: 'steps-newer',
        metricKey: 'steps',
        measuredAtIso: '2026-04-30T00:02:00.000Z',
        valueInt: 1200,
      ),
    );
    final staleStepsInserted = await database.insertMetric(
      _metric(
        id: 'steps-older',
        metricKey: 'steps',
        measuredAtIso: '2026-04-30T00:01:00.000Z',
        valueInt: 1300,
      ),
    );
    final newerCaloriesInserted = await database.insertMetric(
      _metric(
        id: 'calories-newer',
        metricKey: 'calories',
        measuredAtIso: '2026-04-30T00:01:00.000Z',
        valueInt: 20,
      ),
    );

    final rows = await database.loadRecentMetrics(
      wardId: 'ward-1',
      deviceId: 'device-1',
    );

    expect(staleStepsInserted, isFalse);
    expect(newerCaloriesInserted, isTrue);
    expect(
        rows.map((item) => item.id),
        containsAll(<String>[
          'steps-newer',
          'calories-newer',
        ]));
    expect(rows.map((item) => item.id), isNot(contains('steps-older')));

    await database.dispose();
  });

  test('local database ignores stale GPS samples for the same source',
      () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertLocation(
      _location(
        id: 'loc-newer',
        measuredAtIso: '2026-04-30T00:02:00.000Z',
      ),
    );
    final staleInserted = await database.insertLocation(
      _location(
        id: 'loc-older',
        measuredAtIso: '2026-04-30T00:01:00.000Z',
      ),
    );

    final rows = await database.loadRecentLocations(
      wardId: 'ward-1',
      deviceId: 'device-1',
    );

    expect(staleInserted, isFalse);
    expect(rows, hasLength(1));
    expect(rows.single.id, 'loc-newer');

    await database.dispose();
  });

  test('local database keeps runtime logs after upload', () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertRuntimeLog(
      _runtimeLog(
        id: 'newer',
        recordedAtIso: '2026-04-30T00:02:00.000Z',
      ),
    );
    await database.insertRuntimeLog(
      _runtimeLog(
        id: 'older',
        recordedAtIso: '2026-04-30T00:01:00.000Z',
      ),
    );

    final pending = await database.loadPendingRuntimeLogs(limit: 30);
    expect(pending.map((item) => item.id).toList(), <String>[
      'older',
      'newer',
    ]);

    await database.markRuntimeLogsUploaded(
      <String>['older'],
      uploadedAtIso: '2026-04-30T00:03:00.000Z',
    );

    final nextPending = await database.loadPendingRuntimeLogs(limit: 30);
    final recent = await database.loadRecentRuntimeLogs(limit: 30);

    expect(nextPending.map((item) => item.id), <String>['newer']);
    expect(recent.map((item) => item.id), contains('older'));
    expect(
      recent.firstWhere((item) => item.id == 'older').uploadState,
      'uploaded',
    );
    expect(
      recent.firstWhere((item) => item.id == 'older').uploadedAtIso,
      '2026-04-30T00:03:00.000Z',
    );

    await database.dispose();
  });

  test('local database marks runtime logs retryable', () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertRuntimeLog(
      _runtimeLog(
        id: 'retry-me',
        recordedAtIso: '2026-04-30T00:01:00.000Z',
      ),
    );
    await database.markRuntimeLogsRetryable(<String>['retry-me']);

    final pending = await database.loadPendingRuntimeLogs(limit: 30);

    expect(pending, hasLength(1));
    expect(pending.single.uploadState, 'failed_retryable');
    expect(pending.single.uploadAttemptCount, 1);

    await database.dispose();
  });
}

DeviceVitalRecord _vital({
  required String id,
  required String measuredAtIso,
  required int pulse,
}) {
  return DeviceVitalRecord(
    id: id,
    wardId: 'ward-1',
    deviceId: 'device-1',
    sourceAdapterId: 'android_health_background',
    measuredAtIso: measuredAtIso,
    receivedAtIso: '2026-04-30T00:03:00.000Z',
    pulse: pulse,
    spo2: 97,
    batteryPct: 0,
    sourcePackageName: 'health.pkg',
    sourceLabel: 'Health',
    uploadState: 'queued',
  );
}

DeviceMetricRecord _metric({
  required String id,
  required String metricKey,
  required String measuredAtIso,
  required int valueInt,
}) {
  return DeviceMetricRecord(
    id: id,
    wardId: 'ward-1',
    deviceId: 'device-1',
    sourceAdapterId: 'android_health_background',
    metricKey: metricKey,
    unit: metricKey,
    measuredAtIso: measuredAtIso,
    receivedAtIso: '2026-04-30T00:03:00.000Z',
    valueInt: valueInt,
    valueDouble: null,
    windowStartIso: null,
    windowEndIso: null,
    sourcePackageName: 'health.pkg',
    sourceLabel: 'Health',
    uploadState: 'queued',
  );
}

DeviceLocationRecord _location({
  required String id,
  required String measuredAtIso,
}) {
  return DeviceLocationRecord(
    id: id,
    wardId: 'ward-1',
    deviceId: 'device-1',
    sourceAdapterId: 'gps_only',
    measuredAtIso: measuredAtIso,
    receivedAtIso: '2026-04-30T00:03:00.000Z',
    latitude: 55.75,
    longitude: 37.61,
    accuracyM: 30,
    provider: 'geolocator',
    uploadState: 'queued',
  );
}

RuntimeLogRecord _runtimeLog({
  required String id,
  required String recordedAtIso,
}) {
  return RuntimeLogRecord(
    id: id,
    recordedAtIso: recordedAtIso,
    createdAtIso: recordedAtIso,
    scope: 'gps',
    level: 'info',
    message: 'GPS persisted.',
    tags: const <String>['gps', 'persisted'],
    context: const <String, Object?>{
      'operation': 'collect_location',
      'result': 'ok',
    },
    uploadState: 'queued',
    uploadedAtIso: null,
    uploadAttemptCount: 0,
  );
}
