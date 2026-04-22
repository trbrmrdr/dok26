import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/discovered_device.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/ward.dart';
import '../services/device_scan_service.dart';
import '../services/local_cache_service.dart';
import '../services/local_database_backend.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';

class BackgroundRuntime {
  static const DeviceScanService _deviceScanService = DeviceScanService();
  static const PlatformBridgeService _platformBridgeService =
      PlatformBridgeService();
  static const LocationCaptureService _locationCaptureService =
      LocationCaptureService();

  static LocalDatabaseBackend? _localDatabase;
  static Timer? _tickTimer;
  static bool _started = false;
  static bool _tickInFlight = false;

  static Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;
    _localDatabase ??= await createLocalDatabaseBackend();
    unawaited(_tick());
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => unawaited(_tick()),
    );
  }

  static Future<void> _tick() async {
    if (_tickInFlight || kIsWeb) {
      return;
    }

    _tickInFlight = true;
    try {
      final runtime = await _platformBridgeService.inspectRuntime();
      if (!runtime.isAndroid) {
        return;
      }

      final prefsState = await AppPrefsStore.loadPrefsState();
      final deviceRuntime = await AppPrefsStore.loadDeviceRuntime();
      final uiSummary = await AppPrefsStore.loadUiSummary();
      final activeDevice = _resolveActiveDevice(deviceRuntime);
      final wardId = _resolveWardId(uiSummary, activeDevice);

      await _captureLocationIfDue(
        settings: prefsState.settings,
        wardId: wardId,
        activeDevice: activeDevice,
      );

      await _refreshActiveDeviceIfDue(
        runtime: runtime,
        settings: prefsState.settings,
        wardId: wardId,
        deviceRuntime: deviceRuntime,
        activeDevice: activeDevice,
      );
    } catch (_) {
      // Headless runtime should stay alive even if one tick fails.
    } finally {
      _tickInFlight = false;
    }
  }

  static Future<void> _captureLocationIfDue({
    required AppSettings settings,
    required String wardId,
    required DeviceBinding? activeDevice,
  }) async {
    final access = await _locationCaptureService.inspectAccess();
    if (!access.serviceEnabled || !access.permissionGranted) {
      return;
    }

    final locationDeviceId = activeDevice?.deviceId ?? 'phone-only';
    final summary = await _localDatabase!.loadSummary(
      wardId: wardId,
      deviceId: locationDeviceId,
    );
    final lastLocation = summary.lastLocation;
    if (!_shouldCaptureLocation(settings: settings, lastLocation: lastLocation)) {
      return;
    }

    final result = await _locationCaptureService.captureCurrentPosition(
      settings,
      requestPermissionIfNeeded: false,
    );
    if (!result.isSuccess || result.point == null) {
      return;
    }

    final point = result.point!;
    final shouldSkipInsert = result.meetsAccuracyTarget &&
        lastLocation != null &&
        Geolocator.distanceBetween(
              point.latitude,
              point.longitude,
              lastLocation.latitude,
              lastLocation.longitude,
            ) <
            settings.gpsMinDistanceM;

    if (shouldSkipInsert) {
      return;
    }

    final record = DeviceLocationRecord(
      id: 'bg-loc-${DateTime.now().microsecondsSinceEpoch}',
      wardId: wardId,
      deviceId: locationDeviceId,
      sourceAdapterId: activeDevice?.adapterId ?? 'gps_only',
      measuredAtIso: point.measuredAtIso,
      receivedAtIso: DateTime.now().toUtc().toIso8601String(),
      latitude: point.latitude,
      longitude: point.longitude,
      accuracyM: point.accuracyM,
      provider: point.provider,
      uploadState: 'queued',
    );
    await _localDatabase!.insertLocation(record);
  }

  static Future<void> _refreshActiveDeviceIfDue({
    required PlatformRuntimeSnapshot runtime,
    required AppSettings settings,
    required String wardId,
    required DeviceRuntimeState deviceRuntime,
    required DeviceBinding? activeDevice,
  }) async {
    if (activeDevice == null || activeDevice.isTestDevice) {
      return;
    }

    final summary = await _localDatabase!.loadSummary(
      wardId: wardId,
      deviceId: activeDevice.deviceId,
    );
    final lastStateIso =
        summary.lastDeviceState?.recordedAtIso ?? activeDevice.lastSyncAtIso;
    if (!_isStale(lastStateIso, minutes: settings.latestSyncMinutes)) {
      return;
    }

    final results = await Future.wait<DeviceMetricsResult>(<Future<DeviceMetricsResult>>[
      _deviceScanService.collectSystemHealthMetrics(),
      _deviceScanService.collectBleMetrics(activeDevice.deviceId),
    ]);
    final systemResult = results[0];
    final bleResult = results[1];
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final latestSyncIso = _latestSyncIsoFromResults(systemResult, bleResult);
    final nextBinding = activeDevice.copyWith(
      isConnected: bleResult.device?.isConnected ?? activeDevice.isConnected,
      bluetoothName: bleResult.device?.name.trim().isNotEmpty == true
          ? bleResult.device!.name.trim()
          : activeDevice.bluetoothName,
      batteryPct: bleResult.batteryPct ?? activeDevice.batteryPct,
      statusText: _combinedCollectorMessage(systemResult, bleResult),
      lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
      gattServices: bleResult.services
          .map(
            (service) => DeviceGattService(
              uuid: service.uuid,
              isPrimary: service.isPrimary,
              characteristics: service.characteristics
                  .map(
                    (item) => DeviceGattCharacteristic(
                      uuid: item.uuid,
                      propertiesLabel: item.propertiesLabel,
                    ),
                  )
                  .toList(growable: false),
            ),
          )
          .toList(growable: false),
    );

    final nextRuntime = _replaceActiveDevice(deviceRuntime, nextBinding);
    await AppPrefsStore.saveDeviceRuntime(nextRuntime);

    final systemRows = await _persistSystemMetrics(
      wardId: wardId,
      binding: nextBinding,
      result: systemResult,
      nowIso: nowIso,
      latestVital: summary.lastVital,
    );
    final bleRows = await _persistBleMetrics(
      wardId: wardId,
      binding: nextBinding,
      result: bleResult,
      nowIso: nowIso,
      latestVital: summary.lastVital,
    );
    final insertedVitalRows = systemRows + bleRows;
    final syncState = insertedVitalRows > 0
        ? 'background_collectors_saved'
        : (systemResult.isSuccess || bleResult.isSuccess)
            ? 'background_collectors_partial'
            : 'background_collectors_empty';

    await _localDatabase!.insertDeviceState(
      DeviceStateRecord(
        id: 'bg-device-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: nextBinding.deviceId,
        sourceAdapterId: 'android_collectors_background',
        recordedAtIso: nextBinding.lastSyncAtIso ?? nowIso,
        receivedAtIso: nowIso,
        isConnected: nextBinding.isConnected,
        batteryPct: nextBinding.batteryPct,
        syncState: syncState,
        statusText: _combinedCollectorMessage(systemResult, bleResult),
        gattServiceCount: nextBinding.gattServiceCount,
        gattCharacteristicCount: nextBinding.gattCharacteristicCount,
        uploadState: 'queued',
      ),
    );

    if (settings.notifyNewData && insertedVitalRows > 0) {
      await _notifyEventIfAllowed(
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body:
            'Получены новые данные collectors: $insertedVitalRows sample. ${_combinedCollectorMessage(systemResult, bleResult)}',
        notificationId: 8804,
        minMinutes: 2,
      );
    } else if (settings.notifyManualSyncNeeded &&
        syncState == 'background_collectors_empty') {
      final appName = nextBinding.companionApp.trim();
      final body = appName.isEmpty
          ? 'Новых данных от часов нет. Проверь Bluetooth и запусти ручной sync.'
          : 'Новых данных от часов нет. Открой $appName, дождись connected и повтори sync.';
      await _notifyEventIfAllowed(
        key: 'manual_sync_needed',
        marker: '${nextBinding.deviceId}:$syncState',
        title: 'Watch Guard',
        body: body,
        notificationId: 8803,
        minMinutes: 20,
      );
    }
  }

  static Future<int> _persistSystemMetrics({
    required String wardId,
    required DeviceBinding binding,
    required DeviceMetricsResult result,
    required String nowIso,
    required DeviceVitalRecord? latestVital,
  }) async {
    final samples =
        result.samples.where((sample) => sample.hasAnyMetric).toList(growable: false);
    if (samples.isEmpty && result.heartRate == null && result.spo2 == null) {
      return 0;
    }
    var insertedRows = 0;
    if (samples.isNotEmpty) {
      var rollingPulse = latestVital?.pulse ?? 0;
      var rollingSpo2 = latestVital?.spo2 ?? 0;
      for (var index = 0; index < samples.length; index += 1) {
        final sample = samples[index];
        rollingPulse = sample.heartRate ?? rollingPulse;
        rollingSpo2 = sample.spo2 ?? rollingSpo2;
        if (rollingPulse <= 0 && rollingSpo2 <= 0) {
          continue;
        }
        await _localDatabase!.insertVital(
          DeviceVitalRecord(
            id: 'bg-system-vital-${DateTime.now().microsecondsSinceEpoch}-$index',
            wardId: wardId,
            deviceId: binding.deviceId,
            sourceAdapterId: 'android_health_background',
            measuredAtIso:
                sample.sampledAtIso.isEmpty ? nowIso : sample.sampledAtIso,
            receivedAtIso: nowIso,
            pulse: rollingPulse,
            spo2: rollingSpo2,
            batteryPct: binding.batteryPct,
            uploadState: 'queued',
          ),
        );
        insertedRows += 1;
      }
      return insertedRows;
    }

    await _localDatabase!.insertVital(
      DeviceVitalRecord(
        id: 'bg-system-vital-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: binding.deviceId,
        sourceAdapterId: 'android_health_background',
        measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
        receivedAtIso: nowIso,
        pulse: result.heartRate ?? latestVital?.pulse ?? 0,
        spo2: result.spo2 ?? latestVital?.spo2 ?? 0,
        batteryPct: binding.batteryPct,
        uploadState: 'queued',
      ),
    );
    return 1;
  }

  static Future<int> _persistBleMetrics({
    required String wardId,
    required DeviceBinding binding,
    required DeviceMetricsResult result,
    required String nowIso,
    required DeviceVitalRecord? latestVital,
  }) async {
    final samples =
        result.samples.where((sample) => sample.hasAnyMetric).toList(growable: false);
    final fallbackPulse = result.heartRate ?? latestVital?.pulse;
    final fallbackSpo2 = result.spo2 ?? latestVital?.spo2;
    final canPersistVital =
        samples.isNotEmpty || fallbackPulse != null || fallbackSpo2 != null;
    if (!canPersistVital) {
      return 0;
    }

    var insertedRows = 0;
    if (samples.isNotEmpty) {
      var rollingPulse = latestVital?.pulse ?? result.heartRate ?? 0;
      var rollingSpo2 = latestVital?.spo2 ?? result.spo2 ?? 0;
      var rollingBattery = result.batteryPct ?? binding.batteryPct;
      for (var index = 0; index < samples.length; index += 1) {
        final sample = samples[index];
        rollingPulse = sample.heartRate ?? rollingPulse;
        rollingSpo2 = sample.spo2 ?? rollingSpo2;
        rollingBattery = sample.batteryPct ?? rollingBattery;
        if (rollingPulse <= 0 && rollingSpo2 <= 0 && rollingBattery <= 0) {
          continue;
        }
        await _localDatabase!.insertVital(
          DeviceVitalRecord(
            id: 'bg-ble-vital-${DateTime.now().microsecondsSinceEpoch}-$index',
            wardId: wardId,
            deviceId: binding.deviceId,
            sourceAdapterId: 'android_ble_background',
            measuredAtIso:
                sample.sampledAtIso.isEmpty ? nowIso : sample.sampledAtIso,
            receivedAtIso: nowIso,
            pulse: rollingPulse,
            spo2: rollingSpo2,
            batteryPct: rollingBattery,
            uploadState: 'queued',
          ),
        );
        insertedRows += 1;
      }
      return insertedRows;
    }

    await _localDatabase!.insertVital(
      DeviceVitalRecord(
        id: 'bg-ble-vital-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: binding.deviceId,
        sourceAdapterId: 'android_ble_background',
        measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
        receivedAtIso: nowIso,
        pulse: fallbackPulse ?? 0,
        spo2: fallbackSpo2 ?? 0,
        batteryPct: result.batteryPct ?? binding.batteryPct,
        uploadState: 'queued',
      ),
    );
    return 1;
  }

  static String _combinedCollectorMessage(
    DeviceMetricsResult systemResult,
    DeviceMetricsResult bleResult,
  ) {
    final parts = <String>[];
    if (systemResult.message.trim().isNotEmpty) {
      parts.add('L1: ${systemResult.message.trim()}');
    }
    if (bleResult.message.trim().isNotEmpty) {
      parts.add('L2: ${bleResult.message.trim()}');
    }
    return parts.isEmpty ? 'Android collectors завершили sync.' : parts.join(' ');
  }

  static String _latestSyncIsoFromResults(
    DeviceMetricsResult systemResult,
    DeviceMetricsResult bleResult,
  ) {
    final samples = <String>[
      systemResult.sampledAtIso,
      bleResult.sampledAtIso,
    ].where((item) => item.trim().isNotEmpty).toList(growable: false);
    if (samples.isEmpty) {
      return '';
    }
    samples.sort();
    return samples.last;
  }

  static bool _shouldCaptureLocation({
    required AppSettings settings,
    required DeviceLocationRecord? lastLocation,
  }) {
    if (lastLocation == null) {
      return true;
    }
    final measuredAt = DateTime.tryParse(lastLocation.measuredAtIso)?.toUtc();
    if (measuredAt == null) {
      return true;
    }
    final elapsed = DateTime.now().toUtc().difference(measuredAt);
    final poorAccuracy = lastLocation.accuracyM > settings.gpsAccuracyTargetM;
    final targetMinutes = poorAccuracy
        ? _boundedMinutes(settings.gpsRetryPoorAccuracyMinutes, maxMinutes: 60)
        : _boundedMinutes(settings.gpsIntervalMinutes, maxMinutes: 120);
    final targetDelay = Duration(minutes: targetMinutes);
    return elapsed >= targetDelay;
  }

  static bool _isStale(String? isoString, {required int minutes}) {
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(parsed) >=
        Duration(minutes: minutes <= 0 ? 1 : minutes);
  }

  static int _boundedMinutes(int value, {required int maxMinutes}) {
    if (value < 1) {
      return 1;
    }
    if (value > maxMinutes) {
      return maxMinutes;
    }
    return value;
  }

  static DeviceBinding? _resolveActiveDevice(DeviceRuntimeState runtime) {
    final activeId = runtime.activeDeviceId;
    if (activeId != null && activeId.isNotEmpty) {
      for (final device in runtime.connectedDevices) {
        if (device.deviceId == activeId) {
          return device;
        }
      }
    }
    return runtime.deviceBinding ??
        (runtime.connectedDevices.isEmpty ? null : runtime.connectedDevices.first);
  }

  static String _resolveWardId(
    UiSummaryState uiSummary,
    DeviceBinding? activeDevice,
  ) {
    return resolveCanonicalWardId(
      selectedWardId: uiSummary.selectedWardId,
      activeDeviceId: activeDevice?.deviceId,
    );
  }

  static DeviceRuntimeState _replaceActiveDevice(
    DeviceRuntimeState runtime,
    DeviceBinding nextBinding,
  ) {
    final nextDevices = runtime.connectedDevices
        .map(
          (device) =>
              device.deviceId == nextBinding.deviceId ? nextBinding : device,
        )
        .toList(growable: true);
    if (!nextDevices.any((device) => device.deviceId == nextBinding.deviceId)) {
      nextDevices.add(nextBinding);
    }
    return runtime.copyWith(
      connectedDevices: nextDevices,
      activeDeviceId: nextBinding.deviceId,
      deviceBinding: nextBinding,
    );
  }

  static Future<void> _notifyEventIfAllowed({
    required String key,
    required String title,
    required String body,
    required int notificationId,
    String? marker,
    int minMinutes = 0,
  }) async {
    final canNotify = await AppPrefsStore.shouldNotifyEvent(
      key,
      marker: marker,
      minMinutes: minMinutes,
    );
    if (!canNotify) {
      return;
    }
    final shown = await _platformBridgeService.showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    if (shown) {
      await AppPrefsStore.markEventNotified(key, marker: marker);
    }
  }
}
