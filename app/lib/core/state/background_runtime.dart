import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/discovered_device.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/server_sync_state.dart';
import '../models/ward.dart';
import '../models/watch_device_rules.dart';
import '../layers/notifications_layer.dart';
import '../layers/storage_layer.dart';
import '../runtime/runtime_data_core.dart';
import '../runtime/runtime_log.dart';
import '../runtime/runtime_module_event.dart';
import '../runtime/runtime_policy_dispatcher.dart';
import '../services/browser_notification_service.dart';
import '../services/app_update_service.dart';
import '../services/device_scan_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import '../services/server_policy_service.dart';
import '../services/upload_service.dart';

class BackgroundRuntime {
  static const Duration _healthConnectRateLimitBackoff = Duration(minutes: 5);
  static const String _phoneGpsSourceAdapterId = 'phone_gps';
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
      runtimeModuleEvent(
        module: 'runtime',
        step: 'background_tick',
        status: 'started',
        context: <String, Object?>{
          'android': runtime.isAndroid,
          'platform': runtime.platform,
          'serviceActive': runtime.runtimeServiceActive,
          'healthConnectAvailable': runtime.healthConnectAvailable,
        },
      );
      if (!runtime.isAndroid) {
        runtimeModuleEvent(
          module: 'runtime',
          step: 'background_tick',
          status: 'unsupported',
          reason: 'background_runtime_android_only',
          context: <String, Object?>{'platform': runtime.platform},
        );
        return;
      }

      var prefsState = await StorageLayer.loadPrefsState();
      var deviceRuntime = await StorageLayer.loadDeviceRuntime();
      final serverPolicyDecision = RuntimePolicyDispatcher.decide(
        <RuntimeModulePolicyRequest>[
          _serverPolicyRequest(
            prefsState: prefsState,
            serverSyncState: await StorageLayer.loadServerSyncState(),
          ),
        ],
      );
      _logPolicyDecision(serverPolicyDecision);
      prefsState = await _executeServerPolicyDecision(
        decision: serverPolicyDecision,
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
      );

      deviceRuntime = await StorageLayer.loadDeviceRuntime();
      final uiSummary = await StorageLayer.loadUiSummary();
      final activeDevice = _resolveActiveDevice(deviceRuntime);
      final wardId = _resolveWardId(uiSummary, activeDevice);
      final runtimeDecision = RuntimePolicyDispatcher.decide(
        await _buildRuntimePolicyRequests(
          runtime: runtime,
          prefsState: prefsState,
          wardId: wardId,
          activeDevice: activeDevice,
        ),
      );
      _logPolicyDecision(runtimeDecision);
      await _executeRuntimeDecision(
        decision: runtimeDecision,
        runtime: runtime,
        prefsState: prefsState,
        wardId: wardId,
        deviceRuntime: deviceRuntime,
        activeDevice: activeDevice,
      );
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

  static RuntimeModulePolicyRequest _serverPolicyRequest({
    required AppPrefsState prefsState,
    required ServerSyncState serverSyncState,
  }) {
    final intervalSeconds = max(30, prefsState.settings.uploadIntervalSeconds);
    final due = RuntimePolicyDispatcher.isStale(
      serverSyncState.lastPolicyFetchAtIso,
      seconds: intervalSeconds,
    );
    return RuntimeModulePolicyRequest(
      module: 'policy',
      step: RuntimePolicyStep.syncServerPolicy,
      supported: true,
      enabled: true,
      due: due,
      reason: due ? 'server_policy_fetch_due' : 'server_policy_fresh',
      context: <String, Object?>{
        'intervalSeconds': intervalSeconds,
        'lastPolicyFetchAtIso': serverSyncState.lastPolicyFetchAtIso,
        'lastPolicyRevision': serverSyncState.lastPolicyRevision,
        'lastPolicyStatus': serverSyncState.lastPolicyStatus,
      },
    );
  }

  static Future<List<RuntimeModulePolicyRequest>> _buildRuntimePolicyRequests({
    required PlatformRuntimeSnapshot runtime,
    required AppPrefsState prefsState,
    required String wardId,
    required DeviceBinding? activeDevice,
  }) async {
    final settings = prefsState.settings;
    final requests = <RuntimeModulePolicyRequest>[];
    requests.add(
      await _safePolicyRequest(
        module: 'gps',
        step: RuntimePolicyStep.captureGps,
        build: () => _gpsPolicyRequest(
          settings: settings,
          wardId: wardId,
          activeDevice: activeDevice,
        ),
      ),
    );
    requests.add(
      await _safePolicyRequest(
        module: 'watch',
        step: RuntimePolicyStep.refreshWatch,
        build: () => _watchPolicyRequest(
          runtime: runtime,
          settings: settings,
          wardId: wardId,
          activeDevice: activeDevice,
        ),
      ),
    );
    requests.add(
      await _safePolicyRequest(
        module: 'upload',
        step: RuntimePolicyStep.uploadPending,
        build: () => _uploadPolicyRequest(prefsState: prefsState),
      ),
    );
    requests.add(
      await _safePolicyRequest(
        module: 'update',
        step: RuntimePolicyStep.checkAppUpdate,
        build: () => _appUpdatePolicyRequest(settings),
      ),
    );
    return requests;
  }

  static Future<RuntimeModulePolicyRequest> _safePolicyRequest({
    required String module,
    required RuntimePolicyStep step,
    required Future<RuntimeModulePolicyRequest> Function() build,
  }) async {
    try {
      return await build();
    } catch (error, stackTrace) {
      runtimeModuleEvent(
        module: module,
        step: step.label,
        status: 'blocked',
        reason: 'request_build_failed',
        level: 'error',
        error: error,
        stackTrace: stackTrace,
      );
      return RuntimeModulePolicyRequest(
        module: module,
        step: step,
        supported: true,
        enabled: true,
        due: false,
        blocked: true,
        reason: 'request_build_failed',
        context: <String, Object?>{'error': error.toString()},
      );
    }
  }

  static Future<RuntimeModulePolicyRequest> _gpsPolicyRequest({
    required AppSettings settings,
    required String wardId,
    required DeviceBinding? activeDevice,
  }) async {
    if (!settings.gpsEnabled) {
      return const RuntimeModulePolicyRequest(
        module: 'gps',
        step: RuntimePolicyStep.captureGps,
        supported: true,
        enabled: false,
        due: false,
        reason: 'gps_disabled_by_policy',
      );
    }

    final access = await _locationCaptureService.inspectAccess();
    if (!access.serviceEnabled) {
      return RuntimeModulePolicyRequest(
        module: 'gps',
        step: RuntimePolicyStep.captureGps,
        supported: true,
        enabled: true,
        due: true,
        blocked: true,
        reason: 'location_service_disabled',
        context: <String, Object?>{
          'permissionGranted': access.permissionGranted,
          'backgroundGranted': access.backgroundGranted,
          'deniedForever': access.deniedForever,
        },
      );
    }
    if (!access.permissionGranted) {
      return RuntimeModulePolicyRequest(
        module: 'gps',
        step: RuntimePolicyStep.captureGps,
        supported: true,
        enabled: true,
        due: true,
        blocked: true,
        reason: access.deniedForever
            ? 'location_permission_denied_forever'
            : 'location_permission_missing',
        context: <String, Object?>{
          'serviceEnabled': access.serviceEnabled,
          'backgroundGranted': access.backgroundGranted,
          'deniedForever': access.deniedForever,
        },
      );
    }

    final locationDeviceId = activeDevice?.deviceId ?? 'phone-only';
    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: locationDeviceId,
    );
    final lastLocation = summary.lastLocation;
    final due = _shouldCaptureLocation(
      settings: settings,
      lastLocation: lastLocation,
    );
    return RuntimeModulePolicyRequest(
      module: 'gps',
      step: RuntimePolicyStep.captureGps,
      supported: true,
      enabled: true,
      due: due,
      reason: due ? 'gps_capture_due' : 'latest_location_fresh',
      context: <String, Object?>{
        'deviceId': locationDeviceId,
        'lastMeasuredAtIso': lastLocation?.measuredAtIso ?? '',
        'gpsIntervalSeconds': settings.gpsIntervalSeconds,
        'gpsRetryPoorAccuracySeconds': settings.gpsRetryPoorAccuracySeconds,
        'gpsAccuracyTargetM': settings.gpsAccuracyTargetM,
        'sameCoordinateOptimization': false,
      },
    );
  }

  static Future<RuntimeModulePolicyRequest> _watchPolicyRequest({
    required PlatformRuntimeSnapshot runtime,
    required AppSettings settings,
    required String wardId,
    required DeviceBinding? activeDevice,
  }) async {
    final healthRuntimeReady = runtime.healthConnectAvailable &&
        runtime.healthConnectPermissionsGranted;
    final bleRuntimeReady = runtime.bluetoothEnabled &&
        runtime.bluetoothPermissionGranted &&
        runtime.missingBlePermissions.isEmpty;

    if (activeDevice == null) {
      final supported = runtime.healthConnectAvailable;
      final enabled = settings.healthConnectEnabled;
      if (!supported || !enabled) {
        return RuntimeModulePolicyRequest(
          module: 'watch',
          step: RuntimePolicyStep.refreshWatch,
          supported: supported,
          enabled: enabled,
          due: false,
          reason: !supported
              ? 'health_connect_unavailable_without_watch'
              : 'health_connect_disabled_by_policy',
          context: <String, Object?>{'activeDevice': false},
        );
      }
      final summary = await StorageLayer.loadSummary(
        _storageContext!,
        wardId: wardId,
        deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
      );
      final backedOff = _isHealthConnectBackoffActive(
        blockedUntilIso: runtime.healthConnectRateLimitUntilIso,
        lastState: summary.lastDeviceState,
      );
      final due = !backedOff &&
          _isHealthConnectBackgroundDue(
            lastVital: summary.lastVital,
            lastMetric: summary.lastMetric,
            lastState: summary.lastDeviceState,
            settings: settings,
          );
      return RuntimeModulePolicyRequest(
        module: 'watch',
        step: RuntimePolicyStep.refreshWatch,
        supported: supported,
        enabled: enabled,
        due: due,
        blocked: due && !healthRuntimeReady,
        reason: backedOff
            ? 'health_connect_rate_limit_backoff'
            : due
                ? healthRuntimeReady
                    ? 'system_health_due_without_watch'
                    : 'health_connect_permission_missing'
                : 'latest_system_health_fresh',
        context: <String, Object?>{
          'activeDevice': false,
          'healthConnectAvailable': runtime.healthConnectAvailable,
          'healthConnectPermissionsGranted':
              runtime.healthConnectPermissionsGranted,
          'latestSyncSeconds': settings.latestSyncSeconds,
        },
      );
    }

    if (activeDevice.isTestDevice) {
      return RuntimeModulePolicyRequest(
        module: 'watch',
        step: RuntimePolicyStep.refreshWatch,
        supported: true,
        enabled: false,
        due: false,
        reason: 'test_device_ignored_in_release_runtime',
        context: <String, Object?>{'deviceId': activeDevice.deviceId},
      );
    }

    final summary = await StorageLayer.loadSummary(
      _storageContext!,
      wardId: wardId,
      deviceId: activeDevice.deviceId,
    );
    final lastStateIso =
        summary.lastDeviceState?.recordedAtIso ?? activeDevice.lastSyncAtIso;
    final healthBackedOff = _isHealthConnectBackoffActive(
      blockedUntilIso: runtime.healthConnectRateLimitUntilIso,
      lastState: summary.lastDeviceState,
    );
    final healthDue = settings.healthConnectEnabled &&
        runtime.healthConnectAvailable &&
        !healthBackedOff &&
        _isHealthConnectBackgroundDue(
          lastVital: summary.lastVital,
          lastMetric: summary.lastMetric,
          lastState: summary.lastDeviceState,
          settings: settings,
        );
    final bleDue = settings.bleEnabled &&
        _isStale(lastStateIso, seconds: settings.latestSyncSeconds);
    final enabled = settings.healthConnectEnabled || settings.bleEnabled;
    final supported = runtime.healthConnectAvailable || settings.bleEnabled;
    final healthBlocked = healthDue && !healthRuntimeReady;
    final bleBlocked = bleDue && !bleRuntimeReady;
    final due = healthDue || bleDue;
    final blocked =
        due && (!healthDue || healthBlocked) && (!bleDue || bleBlocked);
    final haylou = WatchDeviceRules.shouldUseHaylouFitCloudSdk(activeDevice);
    return RuntimeModulePolicyRequest(
      module: 'watch',
      step: RuntimePolicyStep.refreshWatch,
      supported: supported,
      enabled: enabled,
      due: due,
      blocked: blocked,
      reason: !supported
          ? 'watch_collectors_unsupported'
          : !enabled
              ? 'watch_collectors_disabled_by_policy'
              : blocked
                  ? 'watch_collectors_blocked_by_permissions_or_radios'
                  : due
                      ? haylou
                          ? 'haylou_or_health_collectors_due'
                          : 'watch_collectors_due'
                      : 'latest_watch_data_fresh',
      context: <String, Object?>{
        'deviceId': activeDevice.deviceId,
        'adapterId': activeDevice.adapterId,
        'healthDue': healthDue,
        'healthBlocked': healthBlocked,
        'bleDue': bleDue,
        'bleBlocked': bleBlocked,
        'bluetoothEnabled': runtime.bluetoothEnabled,
        'bluetoothPermissionGranted': runtime.bluetoothPermissionGranted,
        'healthConnectAvailable': runtime.healthConnectAvailable,
        'healthConnectPermissionsGranted':
            runtime.healthConnectPermissionsGranted,
        'latestSyncSeconds': settings.latestSyncSeconds,
        'lastStateIso': lastStateIso,
      },
    );
  }

  static Future<RuntimeModulePolicyRequest> _uploadPolicyRequest({
    required AppPrefsState prefsState,
  }) async {
    final serverState = await StorageLayer.loadServerSyncState();
    final due = RuntimePolicyDispatcher.isStale(
      serverState.lastUploadAtIso,
      seconds: prefsState.settings.uploadIntervalSeconds,
    );
    return RuntimeModulePolicyRequest(
      module: 'upload',
      step: RuntimePolicyStep.uploadPending,
      supported: true,
      enabled: prefsState.settings.uploadEnabled,
      due: due,
      reason: !prefsState.settings.uploadEnabled
          ? 'upload_disabled_by_policy'
          : due
              ? 'upload_interval_due'
              : 'upload_interval_fresh',
      context: <String, Object?>{
        'lastUploadAtIso': serverState.lastUploadAtIso,
        'lastUploadStatus': serverState.lastUploadStatus,
        'lastSuccessfulUploadAtIso': serverState.lastSuccessfulUploadAtIso,
        'uploadIntervalSeconds': prefsState.settings.uploadIntervalSeconds,
        'serverDeviceIdPresent': serverState.serverDeviceId.isNotEmpty,
      },
    );
  }

  static Future<RuntimeModulePolicyRequest> _appUpdatePolicyRequest(
    AppSettings settings,
  ) async {
    final state = await AppUpdateService.loadState();
    final due = state.updateAvailable ||
        state.awaitingInstallConfirmation ||
        state.installNotCompleted ||
        state.needsInstallPermission ||
        RuntimePolicyDispatcher.isStale(
          state.lastCheckedAtIso,
          seconds: max(30, settings.appUpdateCheckIntervalSeconds),
        );
    return RuntimeModulePolicyRequest(
      module: 'update',
      step: RuntimePolicyStep.checkAppUpdate,
      supported: true,
      enabled: settings.appUpdateEnabled,
      due: due,
      reason: !settings.appUpdateEnabled
          ? 'app_update_disabled_by_policy'
          : due
              ? 'app_update_check_due'
              : 'app_update_check_fresh',
      context: <String, Object?>{
        'lastCheckedAtIso': state.lastCheckedAtIso,
        'status': state.status,
        'updateAvailable': state.updateAvailable,
        'appUpdateCheckIntervalSeconds': settings.appUpdateCheckIntervalSeconds,
      },
    );
  }

  static void _logPolicyDecision(RuntimePolicyDecision decision) {
    for (final request in decision.requests) {
      runtimeModuleEvent(
        module: request.module,
        step: request.step.label,
        status: request.decisionStatus,
        reason: request.effectiveReason,
        context: <String, Object?>{
          'scheduled': request.scheduled,
          'priority': request.step.priority,
          ...request.context,
        },
      );
    }
  }

  static Future<AppPrefsState> _executeServerPolicyDecision({
    required RuntimePolicyDecision decision,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
  }) async {
    var nextPrefsState = prefsState;
    for (final scheduled in decision.steps) {
      if (scheduled.step != RuntimePolicyStep.syncServerPolicy) {
        continue;
      }
      runtimeModuleEvent(
        module: scheduled.request.module,
        step: scheduled.step.label,
        status: 'started',
      );
      try {
        nextPrefsState = await _syncServerPolicyIfDue(
          prefsState: nextPrefsState,
          deviceRuntime: deviceRuntime,
        );
        runtimeModuleEvent(
          module: scheduled.request.module,
          step: scheduled.step.label,
          status: 'completed',
        );
      } catch (error, stackTrace) {
        runtimeModuleEvent(
          module: scheduled.request.module,
          step: scheduled.step.label,
          status: 'failed',
          level: 'error',
          error: error,
          stackTrace: stackTrace,
        );
      }
    }
    return nextPrefsState;
  }

  static Future<void> _executeRuntimeDecision({
    required RuntimePolicyDecision decision,
    required PlatformRuntimeSnapshot runtime,
    required AppPrefsState prefsState,
    required String wardId,
    required DeviceRuntimeState deviceRuntime,
    required DeviceBinding? activeDevice,
  }) async {
    for (final scheduled in decision.steps) {
      runtimeModuleEvent(
        module: scheduled.request.module,
        step: scheduled.step.label,
        status: 'started',
      );
      try {
        switch (scheduled.step) {
          case RuntimePolicyStep.syncServerPolicy:
            break;
          case RuntimePolicyStep.captureGps:
            await _captureLocationIfDue(
              settings: prefsState.settings,
              wardId: wardId,
              activeDevice: activeDevice,
            );
            break;
          case RuntimePolicyStep.refreshWatch:
            await _refreshActiveDeviceIfDue(
              runtime: runtime,
              settings: prefsState.settings,
              wardId: wardId,
              deviceRuntime: deviceRuntime,
              activeDevice: activeDevice,
            );
            break;
          case RuntimePolicyStep.uploadPending:
            await _uploadDueChunks(
              prefsState: prefsState,
              deviceRuntime: await StorageLayer.loadDeviceRuntime(),
            );
            break;
          case RuntimePolicyStep.checkAppUpdate:
            await _checkAppUpdate(prefsState: prefsState);
            break;
        }
        runtimeModuleEvent(
          module: scheduled.request.module,
          step: scheduled.step.label,
          status: 'completed',
        );
      } catch (error, stackTrace) {
        runtimeModuleEvent(
          module: scheduled.request.module,
          step: scheduled.step.label,
          status: 'failed',
          level: 'error',
          error: error,
          stackTrace: stackTrace,
        );
      }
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
      runtimeLog(
        'upload',
        'Background ${result.message}',
        persist: result.status == 'failed' ||
            result.locationRows > 0 ||
            result.healthRows > 0 ||
            result.deviceStateRows > 0,
      );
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

    if (applied.notice != null) {
      final noticeResult = await NotificationsLayer.notifyEventIfAllowed(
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
      if (noticeResult.shown || noticeResult.skipped) {
        await StorageLayer.saveServerSyncState(
          applied.serverSyncState.copyWith(
            lastServerNoticeId: applied.notice!.id,
          ),
        );
      }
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
      sourceAdapterId: _phoneGpsSourceAdapterId,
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
    final healthRuntimeReady = runtime.healthConnectAvailable &&
        runtime.healthConnectPermissionsGranted;
    final bleRuntimeReady = runtime.bluetoothEnabled &&
        runtime.bluetoothPermissionGranted &&
        runtime.missingBlePermissions.isEmpty;

    if (activeDevice == null) {
      if (settings.healthConnectEnabled && healthRuntimeReady) {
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
        healthRuntimeReady &&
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
        bleRuntimeReady &&
        _isStale(lastStateIso, seconds: settings.latestSyncSeconds);
    if (WatchDeviceRules.shouldUseHaylouFitCloudSdk(activeDevice)) {
      await _refreshHaylouFitCloudIfDue(
        runtime: runtime,
        settings: settings,
        wardId: wardId,
        deviceRuntime: deviceRuntime,
        activeDevice: activeDevice,
        summary: summary,
        sdkDue: bleDue,
        healthDue: healthDue,
      );
      return;
    }
    if (activeDevice.adapterId == 'zepp_app_sdk') {
      await _refreshZeppHealthConnectIfDue(
        settings: settings,
        wardId: wardId,
        deviceRuntime: deviceRuntime,
        activeDevice: activeDevice,
        summary: summary,
        healthDue: healthDue,
      );
      return;
    }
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

  static Future<void> _refreshHaylouFitCloudIfDue({
    required PlatformRuntimeSnapshot runtime,
    required AppSettings settings,
    required String wardId,
    required DeviceRuntimeState deviceRuntime,
    required DeviceBinding activeDevice,
    required LocalDatabaseSummary summary,
    required bool sdkDue,
    required bool healthDue,
  }) async {
    if (!sdkDue && !healthDue) {
      return;
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    final sdkResult = sdkDue
        ? await _deviceScanService.collectHaylouFitCloudMetrics(
            activeDevice.deviceId,
          )
        : DeviceMetricsResult.error(
            settings.bleEnabled
                ? 'Haylou/FitCloud SDK latest state is still fresh.'
                : 'Haylou/FitCloud SDK module disabled by BLE policy.',
          );
    final sdkRows = await _persistHaylouFitCloudMetrics(
      wardId: wardId,
      binding: activeDevice,
      result: sdkResult,
      nowIso: nowIso,
      latestVital: summary.lastVital,
    );

    var genericBleResult = DeviceMetricsResult.error(
      sdkRows > 0 || _resultHasAnyMetrics(sdkResult)
          ? 'Generic BLE fallback skipped: Haylou/FitCloud SDK already returned data.'
          : 'Generic BLE fallback not needed.',
    );
    var genericBleRows = 0;
    if (sdkDue && sdkRows == 0 && !_resultHasAnyMetrics(sdkResult)) {
      genericBleResult = await _deviceScanService.collectBleMetrics(
        activeDevice.deviceId,
      );
      genericBleRows = await _persistBleMetrics(
        wardId: wardId,
        binding: activeDevice,
        result: genericBleResult,
        nowIso: nowIso,
        latestVital: summary.lastVital,
      );
    }

    var systemResult = DeviceMetricsResult.error(
      runtime.healthConnectAvailable
          ? 'Health Connect fallback skipped: Haylou L2 collector returned data or fallback is not due.'
          : 'Health Connect fallback unavailable on this Android device.',
    );
    var systemRows = 0;
    if (sdkRows + genericBleRows == 0 && healthDue) {
      systemResult = await _deviceScanService.collectSystemHealthMetrics(
        maxLookbackHours: 3,
        expandLookback: false,
      );
      if (!_isHaylouHealthConnectFallbackAllowed(systemResult)) {
        final rejectedMessage =
            _haylouHealthConnectFallbackRejectedMessage(systemResult);
        runtimeLog('health', rejectedMessage);
        systemResult = DeviceMetricsResult.error(rejectedMessage);
      }
      if (systemResult.isSuccess) {
        systemRows = await _persistSystemMetrics(
          wardId: wardId,
          binding: activeDevice,
          result: systemResult,
          nowIso: nowIso,
          latestVital: summary.lastVital,
        );
      }
    }

    final totalRows = sdkRows + genericBleRows + systemRows;
    final combinedMessage = _haylouFitCloudBackgroundMessage(
      sdkResult: sdkResult,
      genericBleResult: genericBleResult,
      systemResult: systemResult,
    );
    final latestSyncIso = _latestSyncIsoFromResults(
      <DeviceMetricsResult>[sdkResult, genericBleResult, systemResult],
    );
    final nextBinding = activeDevice.copyWith(
      isConnected: sdkResult.isSuccess ||
          (genericBleResult.device?.isConnected ?? activeDevice.isConnected),
      bluetoothName: genericBleResult.device?.name.trim().isNotEmpty == true
          ? genericBleResult.device!.name.trim()
          : activeDevice.bluetoothName,
      batteryPct: sdkResult.batteryPct ??
          genericBleResult.batteryPct ??
          activeDevice.batteryPct,
      statusText: combinedMessage,
      lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
      gattServices: genericBleResult.services.isNotEmpty
          ? RuntimeDataCore.mapGattServices(genericBleResult.services)
          : activeDevice.gattServices,
    );

    final nextRuntime = _replaceActiveDevice(deviceRuntime, nextBinding);
    await StorageLayer.saveDeviceRuntime(nextRuntime);
    await StorageLayer.insertDeviceState(
      _storageContext!,
      DeviceStateRecord(
        id: 'bg-haylou-device-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: nextBinding.deviceId,
        sourceAdapterId: _sourceAdapterIdForHaylouBackground(
          sdkRows: sdkRows,
          genericBleRows: genericBleRows,
          systemRows: systemRows,
        ),
        recordedAtIso: nextBinding.lastSyncAtIso ?? nowIso,
        receivedAtIso: nowIso,
        isConnected: nextBinding.isConnected,
        batteryPct: nextBinding.batteryPct,
        syncState: _syncStateForHaylouBackground(
          sdkRows: sdkRows,
          genericBleRows: genericBleRows,
          systemRows: systemRows,
          sdkResult: sdkResult,
          genericBleResult: genericBleResult,
          systemResult: systemResult,
        ),
        statusText: combinedMessage,
        gattServiceCount: nextBinding.gattServiceCount,
        gattCharacteristicCount: nextBinding.gattCharacteristicCount,
        uploadState: 'queued',
      ),
    );

    if (settings.notifyNewData && totalRows > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body:
            'Haylou/FitCloud background sync получил новые данные: $totalRows измерений. $combinedMessage',
        notificationId: 8804,
        minMinutes: 2,
      );
    } else if (settings.notifyManualSyncNeeded && totalRows == 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'manual_sync_needed',
        marker: '${nextBinding.deviceId}:background_haylou_empty',
        title: 'Watch Guard',
        body:
            'Новых данных Haylou/FitCloud нет. Открой Haylou Fun, дождись connected рядом с часами и повтори sync.',
        notificationId: 8803,
        minMinutes: 20,
      );
    }
  }

  static Future<void> _refreshZeppHealthConnectIfDue({
    required AppSettings settings,
    required String wardId,
    required DeviceRuntimeState deviceRuntime,
    required DeviceBinding activeDevice,
    required LocalDatabaseSummary summary,
    required bool healthDue,
  }) async {
    if (!healthDue) {
      return;
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();
    var systemResult = await _deviceScanService.collectSystemHealthMetrics(
      maxLookbackHours: 3,
      expandLookback: false,
    );
    systemResult = _zeppHealthConnectMetricsOnly(systemResult);
    runtimeLog(
      'bg',
      'Zepp Health Connect background sync finished with status=${systemResult.status.name}, sampledAt=${systemResult.sampledAtIso}, message=${systemResult.message}',
    );
    final systemRows = systemResult.isSuccess
        ? await _persistSystemMetrics(
            wardId: wardId,
            binding: activeDevice,
            result: systemResult,
            nowIso: nowIso,
            latestVital: summary.lastVital,
          )
        : 0;
    final hasHr = _resultHasHeartRate(systemResult);
    final latestSyncIso = _latestSyncIsoFromResults(
      <DeviceMetricsResult>[systemResult],
    );
    final nextBinding = activeDevice.copyWith(
      isConnected: systemResult.isSuccess || activeDevice.isConnected,
      statusText: systemResult.message,
      lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
    );

    final nextRuntime = _replaceActiveDevice(deviceRuntime, nextBinding);
    await StorageLayer.saveDeviceRuntime(nextRuntime);
    await StorageLayer.insertDeviceState(
      _storageContext!,
      DeviceStateRecord(
        id: 'bg-zepp-device-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: nextBinding.deviceId,
        sourceAdapterId: 'android_health_background',
        recordedAtIso: nextBinding.lastSyncAtIso ?? nowIso,
        receivedAtIso: nowIso,
        isConnected: nextBinding.isConnected,
        batteryPct: nextBinding.batteryPct,
        syncState: systemRows > 0
            ? hasHr
                ? 'background_zepp_health_hr_saved'
                : 'background_zepp_health_partial_saved'
            : systemResult.isSuccess
                ? 'background_zepp_health_empty'
                : 'background_zepp_health_failed',
        statusText: systemRows > 0 && !hasHr
            ? '${systemResult.message} HR не получен: сохранены только частичные Zepp/Amazfit метрики.'
            : systemResult.message,
        gattServiceCount: nextBinding.gattServiceCount,
        gattCharacteristicCount: nextBinding.gattCharacteristicCount,
        uploadState: 'queued',
      ),
    );

    if (settings.notifyNewData && systemRows > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        NotificationsLayerContext(
          platformBridgeService: _platformBridgeService,
          browserNotificationService: createBrowserNotificationService(),
        ),
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body: hasHr
            ? 'Zepp/Amazfit Health Connect background sync получил HR: $systemRows измерений. ${systemResult.message}'
            : 'Zepp/Amazfit Health Connect background sync получил только частичные метрики без HR: $systemRows строк. ${systemResult.message}',
        notificationId: 8804,
        minMinutes: 2,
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

  static Future<int> _persistHaylouFitCloudMetrics({
    required String wardId,
    required DeviceBinding binding,
    required DeviceMetricsResult result,
    required String nowIso,
    required DeviceVitalRecord? latestVital,
  }) async {
    final vitalResult = _vitalOnlyMetricsResult(result);
    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: _storageContext!,
        wardId: wardId,
        deviceId: binding.deviceId,
        result: vitalResult,
        sourceAdapterId: 'haylou_fitcloud_sdk',
        idPrefix: 'bg-haylou-fitcloud-vital',
        nowIso: nowIso,
        initialPulse: latestVital?.pulse ?? 0,
        initialSpo2: latestVital?.spo2 ?? 0,
        initialBattery: binding.batteryPct,
        skipRowsWithoutData: true,
      ),
    );
    final metricRows = await _persistHaylouFitCloudSteps(
      wardId: wardId,
      binding: binding,
      result: result,
      nowIso: nowIso,
    );
    return vitalRows + metricRows;
  }

  static DeviceMetricsResult _vitalOnlyMetricsResult(
    DeviceMetricsResult result,
  ) {
    return DeviceMetricsResult(
      status: result.status,
      message: result.message,
      device: result.device,
      services: result.services,
      samples: result.samples
          .where((sample) => sample.heartRate != null || sample.spo2 != null)
          .toList(growable: false),
      missingPermissions: result.missingPermissions,
      sampledAtIso: result.sampledAtIso,
      batteryPct: result.batteryPct,
      heartRate: result.heartRate,
      spo2: result.spo2,
      steps: null,
      activeCaloriesKcal: null,
      totalCaloriesKcal: null,
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
      hasBatteryService: result.hasBatteryService,
      hasHeartRateService: result.hasHeartRateService,
      hasPulseOxService: result.hasPulseOxService,
    );
  }

  static Future<int> _persistHaylouFitCloudSteps({
    required String wardId,
    required DeviceBinding binding,
    required DeviceMetricsResult result,
    required String nowIso,
  }) async {
    final stepSamples = result.samples
        .where((sample) => sample.steps != null && sample.steps! > 0)
        .toList(growable: false);
    if (stepSamples.isNotEmpty) {
      var rows = 0;
      for (var index = 0; index < stepSamples.length; index += 1) {
        final sample = stepSamples[index];
        rows += await _insertMetricIfPresent(
          idPrefix: 'bg-haylou-fitcloud-step-$index',
          wardId: wardId,
          binding: binding,
          sourceAdapterId: 'haylou_fitcloud_sdk',
          metricKey: 'steps',
          unit: 'steps',
          measuredAtIso:
              sample.sampledAtIso.isEmpty ? nowIso : sample.sampledAtIso,
          receivedAtIso: nowIso,
          value: sample.steps,
          sourcePackageName: sample.sourcePackageName,
          sourceLabel: sample.sourceLabel,
        );
      }
      return rows;
    }

    return _insertMetricIfPresent(
      idPrefix: 'bg-haylou-fitcloud-step-latest',
      wardId: wardId,
      binding: binding,
      sourceAdapterId: 'haylou_fitcloud_sdk',
      metricKey: 'steps',
      unit: 'steps',
      measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
      receivedAtIso: nowIso,
      value: result.steps,
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
    );
  }

  static Future<int> _insertMetricIfPresent({
    required String idPrefix,
    required String wardId,
    required DeviceBinding binding,
    required String sourceAdapterId,
    required String metricKey,
    required String unit,
    required String measuredAtIso,
    required String receivedAtIso,
    required int? value,
    required String? sourcePackageName,
    required String? sourceLabel,
  }) async {
    if (value == null || value <= 0) {
      return 0;
    }
    final inserted = await StorageLayer.insertMetric(
      _storageContext!,
      DeviceMetricRecord(
        id: '$idPrefix-${DateTime.now().microsecondsSinceEpoch}',
        wardId: wardId,
        deviceId: binding.deviceId,
        sourceAdapterId: sourceAdapterId,
        metricKey: metricKey,
        unit: unit,
        measuredAtIso: measuredAtIso,
        receivedAtIso: receivedAtIso,
        valueInt: value,
        valueDouble: null,
        windowStartIso: null,
        windowEndIso: null,
        sourcePackageName: sourcePackageName ?? '',
        sourceLabel: sourceLabel ?? '',
        uploadState: 'queued',
      ),
    );
    return inserted ? 1 : 0;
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

  static bool _resultHasAnyMetrics(DeviceMetricsResult result) {
    return result.hasAnyMetrics ||
        result.samples.any((sample) => sample.hasAnyMetric);
  }

  static bool _resultHasHeartRate(DeviceMetricsResult result) {
    return (result.heartRate ?? 0) > 0 ||
        result.samples.any((sample) => (sample.heartRate ?? 0) > 0);
  }

  static DeviceMetricsResult _zeppHealthConnectMetricsOnly(
    DeviceMetricsResult result,
  ) {
    if (!_resultHasAnyMetrics(result)) {
      return result;
    }
    if (result.samples.isEmpty) {
      if (WatchDeviceRules.isZeppHealthSource(
        sourcePackageName: result.sourcePackageName,
        sourceLabel: result.sourceLabel,
      )) {
        return result;
      }
      return DeviceMetricsResult.error(
        _zeppHealthConnectRejectedMessage(result),
      );
    }

    final filteredSamples = result.samples
        .where(_sampleMatchesZeppHealthSource)
        .toList(growable: false);
    if (filteredSamples.isEmpty) {
      return DeviceMetricsResult.error(
        _zeppHealthConnectRejectedMessage(result),
      );
    }

    final heartRateSample = _latestSampleWith(
      filteredSamples,
      (sample) => (sample.heartRate ?? 0) > 0,
    );
    final spo2Sample = _latestSampleWith(
      filteredSamples,
      (sample) => (sample.spo2 ?? 0) > 0,
    );
    final stepsSample = _latestSampleWith(
      filteredSamples,
      (sample) => (sample.steps ?? 0) > 0,
    );
    final sourceSample =
        heartRateSample ?? spo2Sample ?? stepsSample ?? filteredSamples.first;
    final messageSuffix = filteredSamples.length == result.samples.length
        ? ''
        : ' Для Zepp background сохранены только samples источника Zepp/Amazfit.';
    return DeviceMetricsResult(
      status: result.status,
      message: '${result.message}$messageSuffix',
      device: result.device,
      services: result.services,
      samples: filteredSamples,
      missingPermissions: result.missingPermissions,
      sampledAtIso: _latestSampleIso(filteredSamples, result.sampledAtIso),
      batteryPct: null,
      heartRate: heartRateSample?.heartRate,
      spo2: spo2Sample?.spo2,
      steps: stepsSample?.steps,
      activeCaloriesKcal: null,
      totalCaloriesKcal: null,
      sourcePackageName: sourceSample.sourcePackageName,
      sourceLabel: sourceSample.sourceLabel,
      hasBatteryService: false,
      hasHeartRateService: heartRateSample != null,
      hasPulseOxService: spo2Sample != null,
    );
  }

  static bool _sampleMatchesZeppHealthSource(BleMetricSample sample) {
    return WatchDeviceRules.isZeppHealthSource(
      sourcePackageName: sample.sourcePackageName,
      sourceLabel: sample.sourceLabel,
      sampleSourceLabels: <String?>[sample.source],
    );
  }

  static String _zeppHealthConnectRejectedMessage(DeviceMetricsResult result) {
    final source = _healthConnectSourceLabel(result);
    return 'Health Connect background найден, но источник $source не относится к Zepp/Amazfit; данные не сохраняем под Zepp device.';
  }

  static BleMetricSample? _latestSampleWith(
    List<BleMetricSample> samples,
    bool Function(BleMetricSample sample) predicate,
  ) {
    final candidates = samples.where(predicate).toList(growable: false);
    if (candidates.isEmpty) {
      return null;
    }
    candidates.sort((left, right) {
      return left.sampledAtIso.compareTo(right.sampledAtIso);
    });
    return candidates.last;
  }

  static String _latestSampleIso(
    List<BleMetricSample> samples,
    String fallbackIso,
  ) {
    final timestamps = samples
        .map((sample) => sample.sampledAtIso)
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);
    if (timestamps.isEmpty) {
      return fallbackIso;
    }
    timestamps.sort();
    return timestamps.last;
  }

  static String _latestSyncIsoFromResults(List<DeviceMetricsResult> results) {
    String latestRaw = '';
    DateTime? latestDate;
    for (final result in results) {
      final raw = result.sampledAtIso.trim();
      if (raw.isEmpty) {
        continue;
      }
      final parsed = DateTime.tryParse(raw)?.toUtc();
      if (parsed == null) {
        latestRaw = latestRaw.isEmpty ? raw : latestRaw;
        continue;
      }
      if (latestDate == null || parsed.isAfter(latestDate)) {
        latestDate = parsed;
        latestRaw = raw;
      }
    }
    return latestRaw;
  }

  static String _haylouFitCloudBackgroundMessage({
    required DeviceMetricsResult sdkResult,
    required DeviceMetricsResult genericBleResult,
    required DeviceMetricsResult systemResult,
  }) {
    final parts = <String>[];
    if (sdkResult.message.trim().isNotEmpty) {
      parts.add('L2 SDK: ${sdkResult.message.trim()}');
    }
    if (genericBleResult.message.trim().isNotEmpty &&
        !genericBleResult.message.contains('skipped') &&
        !genericBleResult.message.contains('not needed')) {
      parts.add('L2 generic: ${genericBleResult.message.trim()}');
    }
    if (systemResult.message.trim().isNotEmpty &&
        !systemResult.message.contains('skipped') &&
        !systemResult.message.contains('unavailable')) {
      parts.add('L1: ${systemResult.message.trim()}');
    }
    return parts.isEmpty
        ? 'Haylou/FitCloud background sync завершился без новых данных.'
        : parts.join(' ');
  }

  static String _sourceAdapterIdForHaylouBackground({
    required int sdkRows,
    required int genericBleRows,
    required int systemRows,
  }) {
    if (sdkRows > 0) {
      return 'haylou_fitcloud_sdk';
    }
    if (genericBleRows > 0) {
      return 'android_ble_background';
    }
    if (systemRows > 0) {
      return 'android_health_background';
    }
    return 'haylou_fitcloud_sdk';
  }

  static bool _isHaylouHealthConnectFallbackAllowed(
    DeviceMetricsResult result,
  ) {
    if (!_resultHasAnyMetrics(result)) {
      return true;
    }
    return WatchDeviceRules.isHaylouFitCloudHealthSource(
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
      sampleSourcePackageNames:
          result.samples.map((sample) => sample.sourcePackageName),
      sampleSourceLabels: result.samples.map((sample) => sample.sourceLabel),
    );
  }

  static String _haylouHealthConnectFallbackRejectedMessage(
    DeviceMetricsResult result,
  ) {
    final source = _healthConnectSourceLabel(result);
    return 'Health Connect fallback найден, но источник $source не относится к Haylou/FitCloud; данные не сохраняем под Haylou device.';
  }

  static String _healthConnectSourceLabel(DeviceMetricsResult result) {
    final label = result.sourceLabel?.trim() ?? '';
    final packageName = result.sourcePackageName?.trim() ?? '';
    if (label.isNotEmpty && packageName.isNotEmpty) {
      return '$label / $packageName';
    }
    if (label.isNotEmpty) {
      return label;
    }
    if (packageName.isNotEmpty) {
      return packageName;
    }
    for (final sample in result.samples) {
      final sampleLabel = sample.sourceLabel?.trim() ?? '';
      final samplePackage = sample.sourcePackageName?.trim() ?? '';
      if (sampleLabel.isNotEmpty && samplePackage.isNotEmpty) {
        return '$sampleLabel / $samplePackage';
      }
      if (sampleLabel.isNotEmpty) {
        return sampleLabel;
      }
      if (samplePackage.isNotEmpty) {
        return samplePackage;
      }
    }
    return 'unknown';
  }

  static String _syncStateForHaylouBackground({
    required int sdkRows,
    required int genericBleRows,
    required int systemRows,
    required DeviceMetricsResult sdkResult,
    required DeviceMetricsResult genericBleResult,
    required DeviceMetricsResult systemResult,
  }) {
    if (sdkRows > 0) {
      return 'background_haylou_fitcloud_sdk_saved';
    }
    if (genericBleRows > 0) {
      return 'background_haylou_generic_ble_saved';
    }
    if (systemRows > 0) {
      return 'background_haylou_health_fallback_saved';
    }
    if (sdkResult.isSuccess) {
      return 'background_haylou_fitcloud_sdk_empty';
    }
    if (genericBleResult.isSuccess || systemResult.isSuccess) {
      return 'background_haylou_fallback_empty';
    }
    return 'background_haylou_fitcloud_sdk_failed';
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
    final latestHrIso = _latestHrSampleIso(lastVital: lastVital);
    if (latestHrIso != null &&
        !_isStale(latestHrIso, seconds: settings.latestSyncSeconds)) {
      return false;
    }
    if (!_isHealthConnectAttemptState(lastState)) {
      return true;
    }
    final recordedAt = DateTime.tryParse(lastState!.recordedAtIso)?.toUtc();
    if (recordedAt == null) {
      return true;
    }
    final latestHrAt =
        latestHrIso == null ? null : DateTime.tryParse(latestHrIso)?.toUtc();
    final lastAttemptIsAfterHr =
        latestHrAt == null || recordedAt.isAfter(latestHrAt);
    if (lastAttemptIsAfterHr &&
        !_isStale(lastState.recordedAtIso,
            seconds: settings.latestSyncSeconds)) {
      return false;
    }
    return true;
  }

  @visibleForTesting
  static bool healthConnectBackgroundDueForTesting({
    required DeviceVitalRecord? lastVital,
    required DeviceMetricRecord? lastMetric,
    required DeviceStateRecord? lastState,
    required AppSettings settings,
  }) {
    return _isHealthConnectBackgroundDue(
      lastVital: lastVital,
      lastMetric: lastMetric,
      lastState: lastState,
      settings: settings,
    );
  }

  static String? _latestHrSampleIso({
    required DeviceVitalRecord? lastVital,
  }) {
    if (lastVital == null || lastVital.pulse <= 0) {
      return null;
    }
    return lastVital.measuredAtIso;
  }

  static bool _isHealthConnectAttemptState(DeviceStateRecord? lastState) {
    if (lastState == null) {
      return false;
    }
    final sourceAdapterId = lastState.sourceAdapterId.trim();
    if (sourceAdapterId == 'android_health_background' ||
        sourceAdapterId == 'android_health_layer' ||
        sourceAdapterId == 'android_collectors_background' ||
        sourceAdapterId == 'android_collectors') {
      return true;
    }
    final syncState = lastState.syncState.toLowerCase();
    final statusText = lastState.statusText.toLowerCase();
    return syncState.contains('health') ||
        statusText.contains('health connect');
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
