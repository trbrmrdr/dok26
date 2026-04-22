import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/discovered_device.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/ward.dart';
import '../layers/notifications_layer.dart';
import '../layers/storage_layer.dart';
import '../runtime/runtime_data_core.dart';
import '../services/device_scan_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';

class BackgroundRuntime {
  static const DeviceScanService _deviceScanService = DeviceScanService();
  static const PlatformBridgeService _platformBridgeService =
      PlatformBridgeService();
  static const LocationCaptureService _locationCaptureService =
      LocationCaptureService();

  static StorageLayerContext? _storageContext;
  static Timer? _tickTimer;
  static bool _started = false;
  static bool _tickInFlight = false;

  static Future<void> start() async {
    if (_started) {
      return;
    }
    _started = true;
    _storageContext ??= await StorageLayer.createContext();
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

      final prefsState = await StorageLayer.loadPrefsState();
      final deviceRuntime = await StorageLayer.loadDeviceRuntime();
      final uiSummary = await StorageLayer.loadUiSummary();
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
    final summary = await StorageLayer.loadSummary(
      _storageContext!,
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
    await StorageLayer.insertLocation(_storageContext!, record);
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

    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: activeDevice.deviceId,
    );
    final lastStateIso =
        summary.lastDeviceState?.recordedAtIso ?? activeDevice.lastSyncAtIso;
    if (!_isStale(lastStateIso, minutes: settings.latestSyncMinutes)) {
      return;
    }

    const systemResult = DeviceMetricsResult(
      status: DeviceMetricsStatus.unsupported,
      message: '',
      device: null,
      services: <BleGattServiceInfo>[],
      samples: <BleMetricSample>[],
      missingPermissions: <String>[],
      sampledAtIso: '',
      batteryPct: null,
      heartRate: null,
      spo2: null,
      hasBatteryService: false,
      hasHeartRateService: false,
      hasPulseOxService: false,
    );
    final bleResult = await _deviceScanService.collectBleMetrics(
      activeDevice.deviceId,
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final collectorSnapshot = RuntimeDataCore.buildCollectorSyncSnapshot(
      currentBinding: activeDevice,
      systemResult: systemResult,
      bleResult: bleResult,
      fallbackNowIso: nowIso,
    );
    final nextBinding = collectorSnapshot.nextBinding;

    final nextRuntime = _replaceActiveDevice(deviceRuntime, nextBinding);
    await StorageLayer.saveDeviceRuntime(nextRuntime);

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

    await StorageLayer.insertDeviceState(
      _storageContext!,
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
        statusText: collectorSnapshot.combinedMessage,
        gattServiceCount: nextBinding.gattServiceCount,
        gattCharacteristicCount: nextBinding.gattCharacteristicCount,
        uploadState: 'queued',
      ),
    );

    if (settings.notifyNewData && insertedVitalRows > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        const NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
        ),
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body:
            'Получены новые данные collectors: $insertedVitalRows sample. ${collectorSnapshot.combinedMessage}',
        notificationId: 8804,
        minMinutes: 2,
      );
    } else if (settings.notifyManualSyncNeeded &&
        syncState == 'background_collectors_empty') {
      final appName = nextBinding.companionApp.trim();
      final body = appName.isEmpty
          ? 'Новых данных от часов нет. Проверь Bluetooth и запусти ручной sync.'
          : 'Новых данных от часов нет. Открой $appName, дождись connected и повтори sync.';
      await NotificationsLayer.notifyEventIfAllowed(
        const NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
        ),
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
    return RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: _storageContext!,
        wardId: wardId,
        deviceId: binding.deviceId,
        result: result,
        sourceAdapterId: 'android_health_background',
        idPrefix: 'bg-system-vital',
        nowIso: nowIso,
        initialPulse: latestVital?.pulse ?? 0,
        initialSpo2: latestVital?.spo2 ?? 0,
        initialBattery: binding.batteryPct,
        skipRowsWithoutData: true,
      ),
    );
  }

  static Future<int> _persistBleMetrics({
    required String wardId,
    required DeviceBinding binding,
    required DeviceMetricsResult result,
    required String nowIso,
    required DeviceVitalRecord? latestVital,
  }) async {
    return RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: _storageContext!,
        wardId: wardId,
        deviceId: binding.deviceId,
        result: result,
        sourceAdapterId: 'android_ble_background',
        idPrefix: 'bg-ble-vital',
        nowIso: nowIso,
        initialPulse: latestVital?.pulse ?? result.heartRate ?? 0,
        initialSpo2: latestVital?.spo2 ?? result.spo2 ?? 0,
        initialBattery: result.batteryPct ?? binding.batteryPct,
        skipRowsWithoutData: true,
        allowBatteryOnlySampleRows: true,
      ),
    );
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

}
