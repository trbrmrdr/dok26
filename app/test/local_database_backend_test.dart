import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/local_records.dart';
import 'package:watch_guard_flutter/core/services/local_database_backend_memory.dart';
import 'package:watch_guard_flutter/core/services/upload_service.dart';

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

  test('local database clears runtime logs without clearing device state',
      () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertRuntimeLog(
      _runtimeLog(
        id: 'log-to-clear',
        recordedAtIso: '2026-04-30T00:01:00.000Z',
      ),
    );
    await database.insertDeviceState(
      _deviceState(
        id: 'device-state-kept',
        recordedAtIso: '2026-04-30T00:02:00.000Z',
      ),
    );

    await database.clearRuntimeLogs();

    expect(await database.loadRecentRuntimeLogs(limit: 30), isEmpty);
    expect(
      (await database.loadRecentDeviceStates(limit: 30)).single.id,
      'device-state-kept',
    );

    await database.dispose();
  });

  test('local database preserves source app identity fields', () async {
    final database = await createLocalDatabaseBackendImpl();

    await database.insertVital(
      _vital(
        id: 'vital-with-app',
        measuredAtIso: '2026-04-30T00:01:00.000Z',
        pulse: 78,
        sourceAppVersion: '1.0.1+34',
        sourceAppPackageName: 'online.dok26.watchguard',
      ),
    );
    await database.insertMetric(
      _metric(
        id: 'metric-with-app',
        metricKey: 'steps',
        measuredAtIso: '2026-04-30T00:02:00.000Z',
        valueInt: 1200,
        sourceAppVersion: '1.0.1+34',
        sourceAppPackageName: 'online.dok26.watchguard',
      ),
    );
    await database.insertLocation(
      _location(
        id: 'location-with-app',
        measuredAtIso: '2026-04-30T00:03:00.000Z',
        sourceAppVersion: '1.0.1+34',
        sourceAppPackageName: 'online.dok26.watchguard',
      ),
    );
    await database.insertDeviceState(
      _deviceState(
        id: 'state-with-app',
        recordedAtIso: '2026-04-30T00:04:00.000Z',
        sourceAppVersion: '1.0.1+34',
        sourceAppPackageName: 'online.dok26.watchguard',
      ),
    );
    await database.insertRuntimeLog(
      _runtimeLog(
        id: 'runtime-with-app',
        recordedAtIso: '2026-04-30T00:05:00.000Z',
        sourceAppVersion: '1.0.1+34',
        sourceAppPackageName: 'online.dok26.watchguard',
      ),
    );

    expect(
      (await database.loadPendingVitals(limit: 30)).single.sourceAppVersion,
      '1.0.1+34',
    );
    expect(
      (await database.loadPendingMetrics(limit: 30))
          .single
          .sourceAppPackageName,
      'online.dok26.watchguard',
    );
    expect(
      (await database.loadPendingLocations(limit: 30)).single.sourceAppVersion,
      '1.0.1+34',
    );
    expect(
      (await database.loadPendingDeviceStates(limit: 30))
          .single
          .sourceAppPackageName,
      'online.dok26.watchguard',
    );
    expect(
      (await database.loadPendingRuntimeLogs(limit: 30))
          .single
          .sourceAppVersion,
      '1.0.1+34',
    );

    await database.dispose();
  });

  test('upload chunk grouping stops at source app identity boundary', () {
    final chunk = UploadService.sameSourceAppChunkForTesting(
      <DeviceLocationRecord>[
        _location(
          id: 'old-1',
          measuredAtIso: '2026-04-30T00:01:00.000Z',
          sourceAppVersion: '1.0.0+33',
          sourceAppPackageName: 'online.dok26.watchguard',
        ),
        _location(
          id: 'old-2',
          measuredAtIso: '2026-04-30T00:02:00.000Z',
          sourceAppVersion: '1.0.0+33',
          sourceAppPackageName: 'online.dok26.watchguard',
        ),
        _location(
          id: 'new-1',
          measuredAtIso: '2026-04-30T00:03:00.000Z',
          sourceAppVersion: '1.0.1+34',
          sourceAppPackageName: 'online.dok26.watchguard',
        ),
      ],
      30,
      sourceAppVersion: (item) => item.sourceAppVersion,
      sourceAppPackageName: (item) => item.sourceAppPackageName,
    );

    expect(chunk.map((item) => item.id), <String>['old-1', 'old-2']);
  });

  test('health upload samples keep vitals and steps separate', () {
    final samples = UploadService.healthSamplesForTesting(
      <DeviceVitalRecord>[
        _vital(
          id: 'hr-row',
          measuredAtIso: '2026-05-02T19:55:00.000Z',
          pulse: 75,
        ),
      ],
      <DeviceMetricRecord>[
        _metric(
          id: 'steps-row',
          metricKey: 'steps',
          measuredAtIso: '2026-05-02T20:01:00.000Z',
          valueInt: 8024,
        ),
      ],
      30,
    );

    expect(samples, hasLength(2));
    expect(samples[0]['t'], '2026-05-02T19:55:00.000Z');
    expect(samples[0]['hr'], 75);
    expect(samples[0]['sourceAdapterId'], 'android_health_background');
    expect(samples[0].containsKey('steps'), isFalse);
    expect(samples[1]['t'], '2026-05-02T20:01:00.000Z');
    expect(samples[1]['steps'], 8024);
    expect(samples[1]['sourceAdapterId'], 'android_health_background');
    expect(samples[1].containsKey('hr'), isFalse);
  });

  test('health upload chunk grouping stops at source adapter boundary', () {
    final samples = UploadService.healthChunkSamplesForTesting(
      <DeviceVitalRecord>[
        _vital(
          id: 'health-connect-row',
          measuredAtIso: '2026-05-02T19:55:00.000Z',
          pulse: 75,
          sourceAdapterId: 'android_health_background',
        ),
        _vital(
          id: 'zepp-row',
          measuredAtIso: '2026-05-02T19:56:00.000Z',
          pulse: 77,
          sourceAdapterId: 'zepp_app_sdk',
        ),
      ],
      const <DeviceMetricRecord>[],
      30,
    );

    expect(samples, hasLength(1));
    expect(samples.single['hr'], 75);
    expect(samples.single['sourceAdapterId'], 'android_health_background');
  });
}

DeviceVitalRecord _vital({
  required String id,
  required String measuredAtIso,
  required int pulse,
  String sourceAdapterId = 'android_health_background',
  String sourceAppVersion = '',
  String sourceAppPackageName = '',
}) {
  return DeviceVitalRecord(
    id: id,
    wardId: 'ward-1',
    deviceId: 'device-1',
    sourceAdapterId: sourceAdapterId,
    measuredAtIso: measuredAtIso,
    receivedAtIso: '2026-04-30T00:03:00.000Z',
    pulse: pulse,
    spo2: 97,
    batteryPct: 0,
    sourcePackageName: 'health.pkg',
    sourceLabel: 'Health',
    uploadState: 'queued',
    sourceAppVersion: sourceAppVersion,
    sourceAppPackageName: sourceAppPackageName,
  );
}

DeviceMetricRecord _metric({
  required String id,
  required String metricKey,
  required String measuredAtIso,
  required int valueInt,
  String sourceAppVersion = '',
  String sourceAppPackageName = '',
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
    sourceAppVersion: sourceAppVersion,
    sourceAppPackageName: sourceAppPackageName,
  );
}

DeviceLocationRecord _location({
  required String id,
  required String measuredAtIso,
  String sourceAppVersion = '',
  String sourceAppPackageName = '',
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
    sourceAppVersion: sourceAppVersion,
    sourceAppPackageName: sourceAppPackageName,
  );
}

RuntimeLogRecord _runtimeLog({
  required String id,
  required String recordedAtIso,
  String sourceAppVersion = '',
  String sourceAppPackageName = '',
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
    sourceAppVersion: sourceAppVersion,
    sourceAppPackageName: sourceAppPackageName,
  );
}

DeviceStateRecord _deviceState({
  required String id,
  required String recordedAtIso,
  String sourceAppVersion = '',
  String sourceAppPackageName = '',
}) {
  return DeviceStateRecord(
    id: id,
    wardId: 'ward-1',
    deviceId: 'device-1',
    sourceAdapterId: 'watch_layer',
    recordedAtIso: recordedAtIso,
    receivedAtIso: '2026-04-30T00:03:00.000Z',
    isConnected: true,
    batteryPct: 75,
    syncState: 'connected',
    statusText: 'Device connected',
    gattServiceCount: 3,
    gattCharacteristicCount: 12,
    uploadState: 'queued',
    sourceAppVersion: sourceAppVersion,
    sourceAppPackageName: sourceAppPackageName,
  );
}
