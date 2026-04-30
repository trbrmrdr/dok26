import 'dart:async';
import 'dart:math';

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
import '../runtime/runtime_log.dart';
import '../services/browser_notification_service.dart';
import '../services/app_update_service.dart';
import '../services/device_scan_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import '../services/server_policy_service.dart';
import '../services/upload_service.dart';

class BackgroundRuntime {
  static const Duration _healthConnectRateLimitBackoff = Duration(minutes: 5);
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
    runtimeLog('bg', 'Background runtime started.');
    _storageContext ??= await StorageLayer.createContext();
    unawaited(_tick());
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(
      const Duration(seconds: 15),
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
      runtimeLog(
        'bg',
        'Tick started: android=${runtime.isAndroid}, serviceActive=${runtime.runtimeServiceActive}, healthConnectAvailable=${runtime.healthConnectAvailable}.',
      );
      if (!runtime.isAndroid) {
        return;
      }

      var prefsState = await StorageLayer.loadPrefsState();
      final deviceRuntime = await StorageLayer.loadDeviceRuntime();
      prefsState = await _syncServerPolicyIfDue(
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
      );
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

      final latestDeviceRuntime = await StorageLayer.loadDeviceRuntime();
      await _uploadDueChunks(
        prefsState: prefsState,
        deviceRuntime: latestDeviceRuntime,
      );
      await _checkAppUpdate(prefsState: prefsState);
    } catch (error, stackTrace) {
      runtimeLog(
        'bg',
        'Tick failed.',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _tickInFlight = false;
    }
  }

  static Future<void> _uploadDueChunks({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
  }) async {
    final context = _storageContext;
    if (context == null) {
      return;
    }
    final serverState = await StorageLayer.loadServerSyncState();
    if (!_isStale(
      serverState.lastUploadAtIso,
      seconds: prefsState.settings.uploadIntervalSeconds,
    )) {
      return;
    }
    final result = await UploadService.uploadDueChunks(
      storageContext: context,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
    );
    if (result.didUpload || result.status == 'failed') {
      runtimeLog('upload', 'Background ${result.message}');
    }
  }

  static Future<void> _checkAppUpdate({
    required AppPrefsState prefsState,
  }) async {
    final result = await AppUpdateService.checkForUpdate(
      settings: prefsState.settings,
      notificationsContext: NotificationsLayerContext(
        platformBridgeService: _platformBridgeService,
        browserNotificationService: createBrowserNotificationService(),
      ),
      allowInstall: false,
    );
    if (result.updateAvailable || result.status == 'failed') {
      runtimeLog('update', 'Background ${result.message}');
    }
  }

  static Future<AppPrefsState> _syncServerPolicyIfDue({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
  }) async {
    final serverState = await StorageLayer.loadServerSyncState();
    final intervalSeconds = max(30, prefsState.settings.uploadIntervalSeconds);
    if (!_isStale(serverState.lastPolicyFetchAtIso, seconds: intervalSeconds)) {
      return prefsState;
    }

    final result = await UploadService.refreshServerBootstrap(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
    );
    var nextServerState = await StorageLayer.loadServerSyncState();
    if (result.bootstrapResponse == null) {
      nextServerState = nextServerState.copyWith(
        lastPolicyStatus: result.isSuccess
            ? 'missing'
            : 'failed: ${result.lastError ?? result.message}',
        lastPolicyFetchAtIso: DateTime.now().toUtc().toIso8601String(),
      );
      await StorageLayer.saveServerSyncState(nextServerState);
      return prefsState;
    }

    final applied = ServerPolicyService.applyBootstrapResponse(
      prefsState: prefsState,
      serverSyncState: nextServerState,
      response: result.bootstrapResponse!,
    );
    await StorageLayer.savePrefsState(applied.prefsState);
    await StorageLayer.saveServerSyncState(applied.serverSyncState);

    if (applied.revisionChanged) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'server_policy_changed',
        marker: applied.serverSyncState.lastPolicyRevision,
        title: 'Watch Guard',
        body:
            'Серверный конфиг активирован: GPS ${applied.prefsState.settings.gpsIntervalSeconds} сек, upload ${applied.prefsState.settings.uploadIntervalSeconds} сек.',
        notificationId: 8812,
      );
    }

    if (applied.notice != null) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'server_notice',
        marker: applied.notice!.id,
        title: applied.notice!.title,
        body: applied.notice!.body,
        notificationId: 8813,
      );
    }

    if (applied.settingsChanged || applied.revisionChanged) {
      runtimeLog('bg', applied.summary);
    }
    return applied.prefsState;
  }

  static Future<void> _captureLocationIfDue({
    required AppSettings settings,
    required String wardId,
    required DeviceBinding? activeDevice,
  }) async {
    if (!settings.gpsEnabled) {
      runtimeLog('bg', 'Location skipped: GPS module disabled by policy.');
      return;
    }
    final access = await _locationCaptureService.inspectAccess();
    if (!access.serviceEnabled || !access.permissionGranted) {
      runtimeLog(
        'bg',
        'Location skipped: serviceEnabled=${access.serviceEnabled}, permissionGranted=${access.permissionGranted}, backgroundGranted=${access.backgroundGranted}.',
      );
      return;
    }

    final locationDeviceId = activeDevice?.deviceId ?? 'phone-only';
    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: locationDeviceId,
    );
    final lastLocation = summary.lastLocation;
    if (!_shouldCaptureLocation(
        settings: settings, lastLocation: lastLocation)) {
      runtimeLog('bg', 'Location skipped: latest point is still fresh enough.');
      return;
    }

    final result = await _locationCaptureService.captureCurrentPosition(
      settings,
      requestPermissionIfNeeded: false,
    );
    if (!result.isSuccess || result.point == null) {
      runtimeLog(
        'bg',
        'Background location capture failed: ${result.status.name}. ${result.message}',
      );
      return;
    }

    final point = result.point!;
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
    final inserted =
        await StorageLayer.insertLocation(_storageContext!, record);
    final movedMeters = lastLocation == null
        ? null
        : Geolocator.distanceBetween(
            point.latitude,
            point.longitude,
            lastLocation.latitude,
            lastLocation.longitude,
          );
    runtimeLog(
      'bg',
      inserted
          ? 'Background location persisted: ${point.coordinateLabel}, accuracy=${point.accuracyM.toStringAsFixed(0)} m, moved=${movedMeters?.toStringAsFixed(1) ?? 'n/a'} m.'
          : 'Background location skipped by storage because measuredAt=${point.measuredAtIso} is not newer than the latest stored point for this source.',
    );
  }

  static Future<void> _refreshActiveDeviceIfDue({
    required PlatformRuntimeSnapshot runtime,
    required AppSettings settings,
    required String wardId,
    required DeviceRuntimeState deviceRuntime,
    required DeviceBinding? activeDevice,
  }) async {
    if (activeDevice == null) {
      if (settings.healthConnectEnabled && runtime.healthConnectAvailable) {
        await _refreshSystemHealthIfDueWithoutDevice(
          runtime: runtime,
          settings: settings,
          wardId: wardId,
        );
      }
      return;
    }

    if (activeDevice.isTestDevice) {
      return;
    }

    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: activeDevice.deviceId,
    );
    final lastStateIso =
        summary.lastDeviceState?.recordedAtIso ?? activeDevice.lastSyncAtIso;
    final healthDue = settings.healthConnectEnabled &&
        runtime.healthConnectAvailable &&
        !_isHealthConnectBackoffActive(
          blockedUntilIso: runtime.healthConnectRateLimitUntilIso,
          lastState: summary.lastDeviceState,
        ) &&
        _isHealthConnectBackgroundDue(
          lastVital: summary.lastVital,
          lastMetric: summary.lastMetric,
          lastState: summary.lastDeviceState,
          settings: settings,
        );
    final bleDue = settings.bleEnabled &&
        _isStale(lastStateIso, seconds: settings.latestSyncSeconds);
    if (!healthDue && !bleDue) {
      return;
    }

    final systemResult = healthDue
        ? await _deviceScanService.collectSystemHealthMetrics(
            maxLookbackHours: 3,
            expandLookback: false,
          )
        : DeviceMetricsResult.error(
            settings.healthConnectEnabled
                ? 'Health Connect latest measurement is still fresh or temporarily backed off.'
                : 'Health Connect module disabled by policy.',
          );
    final bleResult = bleDue
        ? await _deviceScanService.collectBleMetrics(
            activeDevice.deviceId,
          )
        : DeviceMetricsResult.error(
            settings.bleEnabled
                ? 'BLE latest state is still fresh.'
                : 'BLE module disabled by policy.',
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
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body:
            'Получены новые данные collectors: $insertedVitalRows измерений. ${collectorSnapshot.combinedMessage}',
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
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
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

  static Future<void> _refreshSystemHealthIfDueWithoutDevice({
    required PlatformRuntimeSnapshot runtime,
    required AppSettings settings,
    required String wardId,
  }) async {
    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
    );
    if (_isHealthConnectBackoffActive(
      blockedUntilIso: runtime.healthConnectRateLimitUntilIso,
      lastState: summary.lastDeviceState,
    )) {
      runtimeLog(
        'bg',
        'Health Connect background sync skipped because recent rate limit backoff is still active.',
      );
      return;
    }
    if (!_isHealthConnectBackgroundDue(
      lastVital: summary.lastVital,
      lastMetric: summary.lastMetric,
      lastState: summary.lastDeviceState,
      settings: settings,
    )) {
      runtimeLog(
        'bg',
        'Health Connect background sync skipped because latest health measurement or latest attempt is still inside latestSyncSeconds=${settings.latestSyncSeconds}.',
      );
      return;
    }

    final systemResult = await _deviceScanService.collectSystemHealthMetrics(
      maxLookbackHours: 3,
      expandLookback: false,
    );
    runtimeLog(
      'bg',
      'Health Connect background sync finished with status=${systemResult.status.name}, sampledAt=${systemResult.sampledAtIso}, message=${systemResult.message}',
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final binding = _systemHealthBinding(
      sampledAtIso: systemResult.sampledAtIso,
      statusText: systemResult.message,
    );
    final insertedRows = await _persistSystemMetrics(
      wardId: wardId,
      binding: binding,
      result: systemResult,
      nowIso: nowIso,
      latestVital: summary.lastVital,
    );

    await StorageLayer.insertDeviceState(
      _storageContext!,
      DeviceStateRecord(
        id: 'bg-device-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
        sourceAdapterId: 'android_health_background',
        recordedAtIso: systemResult.sampledAtIso.isEmpty
            ? nowIso
            : systemResult.sampledAtIso,
        receivedAtIso: nowIso,
        isConnected: true,
        batteryPct: null,
        syncState: insertedRows > 0
            ? 'background_system_health_saved'
            : systemResult.status == DeviceMetricsStatus.rateLimited
                ? 'background_system_health_rate_limited'
                : systemResult.isSuccess
                    ? 'background_system_health_empty'
                    : 'background_system_health_failed',
        statusText: systemResult.message,
        gattServiceCount: 0,
        gattCharacteristicCount: 0,
        uploadState: 'queued',
      ),
    );

    if (settings.notifyNewData && insertedRows > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'watch_new_data',
        marker: systemResult.sampledAtIso.isEmpty
            ? nowIso
            : systemResult.sampledAtIso,
        title: 'Watch Guard',
        body:
            'Health Connect принёс новые данные: $insertedRows измерений. ${systemResult.message}',
        notificationId: 8804,
        minMinutes: 2,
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
    final vitalRows = await RuntimeDataCore.persistMetricSeries(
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
    final metricRows = await RuntimeDataCore.persistSupplementalMetrics(
      storageContext: _storageContext!,
      wardId: wardId,
      deviceId: binding.deviceId,
      sourceAdapterId: 'android_health_background',
      result: result,
      idPrefix: 'bg-system-vital',
      nowIso: nowIso,
    );
    return vitalRows + metricRows;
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
    final targetSeconds = poorAccuracy
        ? _boundedSeconds(
            settings.gpsRetryPoorAccuracySeconds,
            maxSeconds: 3600,
          )
        : _boundedSeconds(
            settings.gpsIntervalSeconds,
            maxSeconds: 7200,
          );
    final targetDelay = Duration(seconds: targetSeconds);
    return elapsed >= targetDelay;
  }

  static bool _isStale(String? isoString, {required int seconds}) {
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(parsed) >=
        Duration(seconds: seconds <= 0 ? 1 : seconds);
  }

  static int _boundedSeconds(int value, {required int maxSeconds}) {
    if (value < 1) {
      return 1;
    }
    if (value > maxSeconds) {
      return maxSeconds;
    }
    return value;
  }

  static bool _isRecentHealthConnectRateLimited(
    DeviceStateRecord? lastState,
  ) {
    if (lastState == null) {
      return false;
    }
    final normalized =
        '${lastState.syncState} ${lastState.statusText}'.toLowerCase();
    if (!normalized.contains('rate_limited') &&
        !normalized.contains('rate limited request quota')) {
      return false;
    }
    final recordedAt = DateTime.tryParse(lastState.recordedAtIso)?.toUtc();
    if (recordedAt == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(recordedAt) <
        _healthConnectRateLimitBackoff;
  }

  static bool _isHealthConnectBackoffActive({
    required String? blockedUntilIso,
    required DeviceStateRecord? lastState,
  }) {
    final blockedUntil = DateTime.tryParse(blockedUntilIso ?? '')?.toUtc();
    if (blockedUntil != null && blockedUntil.isAfter(DateTime.now().toUtc())) {
      return true;
    }
    return _isRecentHealthConnectRateLimited(lastState);
  }

  static bool _isHealthConnectBackgroundDue({
    required DeviceVitalRecord? lastVital,
    required DeviceMetricRecord? lastMetric,
    required DeviceStateRecord? lastState,
    required AppSettings settings,
  }) {
    final latestSampleIso = _latestHealthSampleIso(
      lastVital: lastVital,
      lastMetric: lastMetric,
    );
    if (latestSampleIso != null &&
        !_isStale(latestSampleIso, seconds: settings.latestSyncSeconds)) {
      return false;
    }
    if (lastState == null) {
      return true;
    }
    final recordedAt = DateTime.tryParse(lastState.recordedAtIso)?.toUtc();
    if (recordedAt == null) {
      return true;
    }
    final latestSampleAt = latestSampleIso == null
        ? null
        : DateTime.tryParse(latestSampleIso)?.toUtc();
    final lastAttemptIsAfterSample =
        latestSampleAt == null || recordedAt.isAfter(latestSampleAt);
    if (lastAttemptIsAfterSample &&
        !_isStale(lastState.recordedAtIso,
            seconds: settings.latestSyncSeconds)) {
      return false;
    }
    return true;
  }

  static String? _latestHealthSampleIso({
    required DeviceVitalRecord? lastVital,
    required DeviceMetricRecord? lastMetric,
  }) {
    final vitalAt = DateTime.tryParse(lastVital?.measuredAtIso ?? '')?.toUtc();
    final metricAt =
        DateTime.tryParse(lastMetric?.measuredAtIso ?? '')?.toUtc();
    if (vitalAt == null && metricAt == null) {
      return null;
    }
    if (metricAt == null || (vitalAt != null && vitalAt.isAfter(metricAt))) {
      return lastVital?.measuredAtIso;
    }
    return lastMetric?.measuredAtIso;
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
        (runtime.connectedDevices.isEmpty
            ? null
            : runtime.connectedDevices.first);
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

  static DeviceBinding _systemHealthBinding({
    required String? sampledAtIso,
    required String statusText,
  }) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    return DeviceBinding(
      deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
      adapterId: 'health_layer',
      adapterLabel: 'Health Layer',
      layerLabel: 'L1 · Health layer',
      watchModel: 'Health Connect',
      firmwareVersion: 'health-connect',
      isConnected: true,
      batteryPct: 0,
      statusText: statusText,
      platform: 'android',
      companionApp: '',
      bluetoothName: '',
      addedAtIso: nowIso,
      lastSyncAtIso: sampledAtIso?.isNotEmpty == true ? sampledAtIso : nowIso,
      isTestDevice: false,
    );
  }
}
