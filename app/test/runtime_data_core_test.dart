import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/layers/storage_layer.dart';
import 'package:watch_guard_flutter/core/models/discovered_device.dart';
import 'package:watch_guard_flutter/core/runtime/runtime_data_core.dart';
import 'package:watch_guard_flutter/core/services/local_database_backend_memory.dart';

void main() {
  test('steps-only samples do not create carried-forward pulse rows', () async {
    final database = await createLocalDatabaseBackendImpl();
    final storageContext = StorageLayerContext(localDatabase: database);
    final result = _metricsResult(
      sampledAtIso: '2026-05-02T20:01:00.000Z',
      samples: const <BleMetricSample>[
        BleMetricSample(
          sampledAtIso: '2026-05-02T20:01:00.000Z',
          source: 'health_connect:com.huami.watch.hmwatchmanager',
          heartRate: null,
          spo2: null,
          batteryPct: null,
          steps: 8024,
          activeCaloriesKcal: null,
          totalCaloriesKcal: null,
          sourcePackageName: 'com.huami.watch.hmwatchmanager',
          sourceLabel: 'Zepp',
        ),
      ],
    );

    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: storageContext,
        wardId: 'ward-1',
        deviceId: 'android-health-connect',
        result: result,
        sourceAdapterId: 'android_health_background',
        idPrefix: 'test-health',
        nowIso: '2026-05-02T20:02:00.000Z',
        initialPulse: 72,
        initialSpo2: 97,
        initialBattery: 0,
      ),
    );
    final metricRows = await RuntimeDataCore.persistSupplementalMetrics(
      storageContext: storageContext,
      wardId: 'ward-1',
      deviceId: 'android-health-connect',
      sourceAdapterId: 'android_health_background',
      result: result,
      idPrefix: 'test-health',
      nowIso: '2026-05-02T20:02:00.000Z',
    );

    expect(vitalRows, 0);
    expect(metricRows, 1);
    expect(await database.loadRecentVitals(limit: 10), isEmpty);
    final metrics = await database.loadRecentMetrics(limit: 10);
    expect(metrics, hasLength(1));
    expect(metrics.single.metricKey, 'steps');
    expect(metrics.single.valueInt, 8024);
    expect(metrics.single.measuredAtIso, '2026-05-02T20:01:00.000Z');

    await database.dispose();
  });

  test('HR samples persist with their own measurement timestamp', () async {
    final database = await createLocalDatabaseBackendImpl();
    final storageContext = StorageLayerContext(localDatabase: database);
    final result = _metricsResult(
      sampledAtIso: '2026-05-02T20:01:00.000Z',
      samples: const <BleMetricSample>[
        BleMetricSample(
          sampledAtIso: '2026-05-02T19:55:00.000Z',
          source: 'health_connect:com.huami.watch.hmwatchmanager',
          heartRate: 75,
          spo2: null,
          batteryPct: null,
          steps: null,
          activeCaloriesKcal: null,
          totalCaloriesKcal: null,
          sourcePackageName: 'com.huami.watch.hmwatchmanager',
          sourceLabel: 'Zepp',
        ),
        BleMetricSample(
          sampledAtIso: '2026-05-02T20:01:00.000Z',
          source: 'health_connect:com.huami.watch.hmwatchmanager',
          heartRate: null,
          spo2: null,
          batteryPct: null,
          steps: 8024,
          activeCaloriesKcal: null,
          totalCaloriesKcal: null,
          sourcePackageName: 'com.huami.watch.hmwatchmanager',
          sourceLabel: 'Zepp',
        ),
      ],
    );

    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: storageContext,
        wardId: 'ward-1',
        deviceId: 'android-health-connect',
        result: result,
        sourceAdapterId: 'android_health_background',
        idPrefix: 'test-health',
        nowIso: '2026-05-02T20:02:00.000Z',
        initialPulse: 72,
        initialSpo2: 97,
        initialBattery: 0,
      ),
    );
    final metricRows = await RuntimeDataCore.persistSupplementalMetrics(
      storageContext: storageContext,
      wardId: 'ward-1',
      deviceId: 'android-health-connect',
      sourceAdapterId: 'android_health_background',
      result: result,
      idPrefix: 'test-health',
      nowIso: '2026-05-02T20:02:00.000Z',
    );

    expect(vitalRows, 1);
    expect(metricRows, 1);
    final vitals = await database.loadRecentVitals(limit: 10);
    expect(vitals, hasLength(1));
    expect(vitals.single.pulse, 75);
    expect(vitals.single.spo2, 0);
    expect(vitals.single.measuredAtIso, '2026-05-02T19:55:00.000Z');

    final metrics = await database.loadRecentMetrics(limit: 10);
    expect(metrics.single.metricKey, 'steps');
    expect(metrics.single.measuredAtIso, '2026-05-02T20:01:00.000Z');

    await database.dispose();
  });

  test('vital samples at the same timestamp are merged before dedupe',
      () async {
    final database = await createLocalDatabaseBackendImpl();
    final storageContext = StorageLayerContext(localDatabase: database);
    final result = _metricsResult(
      sampledAtIso: '2026-05-02T19:55:00.000Z',
      samples: const <BleMetricSample>[
        BleMetricSample(
          sampledAtIso: '2026-05-02T19:55:00.000Z',
          source: 'health_connect:com.huami.watch.hmwatchmanager',
          heartRate: 75,
          spo2: null,
          batteryPct: null,
          steps: null,
          activeCaloriesKcal: null,
          totalCaloriesKcal: null,
          sourcePackageName: 'com.huami.watch.hmwatchmanager',
          sourceLabel: 'Zepp',
        ),
        BleMetricSample(
          sampledAtIso: '2026-05-02T19:55:00.000Z',
          source: 'health_connect:com.huami.watch.hmwatchmanager',
          heartRate: null,
          spo2: 97,
          batteryPct: null,
          steps: null,
          activeCaloriesKcal: null,
          totalCaloriesKcal: null,
          sourcePackageName: 'com.huami.watch.hmwatchmanager',
          sourceLabel: 'Zepp',
        ),
      ],
    );

    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: storageContext,
        wardId: 'ward-1',
        deviceId: 'android-health-connect',
        result: result,
        sourceAdapterId: 'android_health_background',
        idPrefix: 'test-health',
        nowIso: '2026-05-02T20:02:00.000Z',
        initialPulse: 0,
        initialSpo2: 0,
        initialBattery: 0,
      ),
    );

    expect(vitalRows, 1);
    final vitals = await database.loadRecentVitals(limit: 10);
    expect(vitals, hasLength(1));
    expect(vitals.single.pulse, 75);
    expect(vitals.single.spo2, 97);
    expect(vitals.single.measuredAtIso, '2026-05-02T19:55:00.000Z');

    await database.dispose();
  });
}

DeviceMetricsResult _metricsResult({
  required String sampledAtIso,
  required List<BleMetricSample> samples,
}) {
  return DeviceMetricsResult(
    status: DeviceMetricsStatus.ok,
    message: 'Health Connect updated.',
    device: null,
    services: const <BleGattServiceInfo>[],
    samples: samples,
    missingPermissions: const <String>[],
    sampledAtIso: sampledAtIso,
    batteryPct: null,
    heartRate: samples
        .where((item) => item.heartRate != null)
        .map((item) => item.heartRate)
        .lastOrNull,
    spo2: samples
        .where((item) => item.spo2 != null)
        .map((item) => item.spo2)
        .lastOrNull,
    steps: samples
        .where((item) => item.steps != null)
        .map((item) => item.steps)
        .lastOrNull,
    activeCaloriesKcal: null,
    totalCaloriesKcal: null,
    sourcePackageName: 'com.huami.watch.hmwatchmanager',
    sourceLabel: 'Zepp',
    hasBatteryService: false,
    hasHeartRateService: samples.any((item) => item.heartRate != null),
    hasPulseOxService: samples.any((item) => item.spo2 != null),
  );
}
