import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/forms.dart';
import 'package:watch_guard_flutter/core/models/local_records.dart';
import 'package:watch_guard_flutter/core/state/background_runtime.dart';

void main() {
  test('fresh steps do not make Health Connect HR collection fresh', () {
    final settings = _settings(latestSyncSeconds: 60);
    final due = BackgroundRuntime.healthConnectBackgroundDueForTesting(
      lastVital: null,
      lastMetric: _stepsMetric(_isoSecondsAgo(5)),
      lastState: null,
      settings: settings,
    );

    expect(due, isTrue);
  });

  test('fresh HR sample makes Health Connect HR collection fresh', () {
    final settings = _settings(latestSyncSeconds: 60);
    final due = BackgroundRuntime.healthConnectBackgroundDueForTesting(
      lastVital: _vital(_isoSecondsAgo(5), pulse: 76),
      lastMetric: _stepsMetric(_isoSecondsAgo(5)),
      lastState: null,
      settings: settings,
    );

    expect(due, isFalse);
  });

  test('fresh non-HR vital does not make Health Connect HR collection fresh',
      () {
    final settings = _settings(latestSyncSeconds: 60);
    final due = BackgroundRuntime.healthConnectBackgroundDueForTesting(
      lastVital: _vital(_isoSecondsAgo(5), spo2: 97),
      lastMetric: null,
      lastState: null,
      settings: settings,
    );

    expect(due, isTrue);
  });

  test('recent Health Connect attempt throttles the next HR attempt', () {
    final settings = _settings(latestSyncSeconds: 60);
    final due = BackgroundRuntime.healthConnectBackgroundDueForTesting(
      lastVital: null,
      lastMetric: _stepsMetric(_isoSecondsAgo(5)),
      lastState: _deviceState(
        _isoSecondsAgo(5),
        sourceAdapterId: 'android_health_background',
        syncState: 'background_system_health_empty',
      ),
      settings: settings,
    );

    expect(due, isFalse);
  });

  test('recent vendor SDK state does not throttle Health Connect HR attempts',
      () {
    final settings = _settings(latestSyncSeconds: 60);
    final due = BackgroundRuntime.healthConnectBackgroundDueForTesting(
      lastVital: null,
      lastMetric: _stepsMetric(_isoSecondsAgo(5)),
      lastState: _deviceState(
        _isoSecondsAgo(5),
        sourceAdapterId: 'haylou_fitcloud_sdk',
        syncState: 'background_haylou_fitcloud_sdk_empty',
      ),
      settings: settings,
    );

    expect(due, isTrue);
  });
}

AppSettings _settings({required int latestSyncSeconds}) =>
    AppSettings.fromJson(<String, dynamic>{
      'latestSyncSeconds': latestSyncSeconds,
    });

String _isoSecondsAgo(int seconds) => DateTime.now()
    .toUtc()
    .subtract(Duration(seconds: seconds))
    .toIso8601String();

DeviceVitalRecord _vital(
  String measuredAtIso, {
  int pulse = 0,
  int spo2 = 0,
}) =>
    DeviceVitalRecord(
      id: 'vital-$measuredAtIso',
      wardId: 'ward-1',
      deviceId: 'zepp-watch',
      sourceAdapterId: 'android_health_background',
      measuredAtIso: measuredAtIso,
      receivedAtIso: measuredAtIso,
      pulse: pulse,
      spo2: spo2,
      batteryPct: 0,
      sourcePackageName: 'com.huami.watch.hmwatchmanager',
      sourceLabel: 'Zepp',
      uploadState: 'uploaded',
    );

DeviceMetricRecord _stepsMetric(String measuredAtIso) => DeviceMetricRecord(
      id: 'steps-$measuredAtIso',
      wardId: 'ward-1',
      deviceId: 'zepp-watch',
      sourceAdapterId: 'android_health_background',
      metricKey: 'steps',
      unit: 'steps',
      measuredAtIso: measuredAtIso,
      receivedAtIso: measuredAtIso,
      valueInt: 1200,
      valueDouble: null,
      windowStartIso: null,
      windowEndIso: null,
      sourcePackageName: 'com.huami.watch.hmwatchmanager',
      sourceLabel: 'Zepp',
      uploadState: 'uploaded',
    );

DeviceStateRecord _deviceState(
  String recordedAtIso, {
  required String sourceAdapterId,
  required String syncState,
}) =>
    DeviceStateRecord(
      id: 'state-$recordedAtIso',
      wardId: 'ward-1',
      deviceId: 'zepp-watch',
      sourceAdapterId: sourceAdapterId,
      recordedAtIso: recordedAtIso,
      receivedAtIso: recordedAtIso,
      isConnected: true,
      batteryPct: null,
      syncState: syncState,
      statusText: syncState,
      gattServiceCount: 0,
      gattCharacteristicCount: 0,
      uploadState: 'uploaded',
    );
