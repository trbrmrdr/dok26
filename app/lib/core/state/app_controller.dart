import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../helpers/time_helper.dart';
import '../models/app_permission.dart';
import '../models/discovered_device.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/server_sync_state.dart';
import '../models/ward.dart';
import '../models/watch_device_rules.dart';
import '../models/watch_diagnostics.dart';
import '../layers/boot_layer.dart';
import '../layers/gps_layer.dart';
import '../layers/notifications_layer.dart';
import '../layers/permissions_layer.dart';
import '../layers/profile_layer.dart';
import '../layers/storage_layer.dart';
import '../layers/watch_layer.dart';
import '../runtime/app_debug_console.dart';
import '../runtime/runtime_log.dart';
import '../services/app_update_service.dart';
import '../services/browser_notification_service.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/gps_policy_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import '../services/server_policy_service.dart';
import '../services/upload_service.dart';
import '../sync/connector_adapter.dart';

part 'app_controller_devices.dart';
part 'app_controller_runtime.dart';

void _bootLog(String message) {
  AppDebugConsole.log('boot', message);
  developer.log(message, name: 'WatchGuardBoot');
  // ignore: avoid_print
  print('WG_BOOT $message');
}

class AppController extends ChangeNotifier {
  AppController._({
    required DeviceLabService deviceLab,
    required DeviceScanService deviceScanService,
    required PlatformBridgeService platformBridgeService,
    required BrowserNotificationService browserNotificationService,
    required StorageLayerContext storageContext,
    required LocationCaptureService locationCaptureService,
    required GpsPolicyService gpsPolicyService,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required UiSummaryState uiSummary,
    required LocalDatabaseSummary localDatabaseSummary,
    required List<DeviceVitalRecord> recentVitalRecords,
    required List<DeviceMetricRecord> recentMetricRecords,
    required List<DeviceLocationRecord> recentLocationRecords,
    required List<DeviceStateRecord> recentDeviceStateRecords,
    required ServerSyncState serverSyncState,
    required AppUpdateState appUpdateState,
    required String appVersionLabel,
  })  : _storageContext = storageContext,
        _locationCaptureService = locationCaptureService,
        _platformBridgeService = platformBridgeService,
        _browserNotificationService = browserNotificationService,
        _deviceLab = deviceLab,
        _deviceScanService = deviceScanService,
        _gpsPolicyService = gpsPolicyService,
        _prefsState = prefsState,
        _deviceRuntime = deviceRuntime,
        _uiSummary = uiSummary,
        _localDatabaseSummary = localDatabaseSummary,
        _recentVitalRecords = recentVitalRecords,
        _recentMetricRecords = recentMetricRecords,
        _recentLocationRecords = recentLocationRecords,
        _recentDeviceStateRecords = recentDeviceStateRecords,
        _serverSyncState = serverSyncState,
        _appUpdateState = appUpdateState,
        _appVersionLabel = appVersionLabel;

  final StorageLayerContext _storageContext;
  final LocationCaptureService _locationCaptureService;
  final PlatformBridgeService _platformBridgeService;
  final BrowserNotificationService _browserNotificationService;
  final DeviceLabService _deviceLab;
  final DeviceScanService _deviceScanService;
  final GpsPolicyService _gpsPolicyService;

  AppPrefsState _prefsState;
  DeviceRuntimeState _deviceRuntime;
  UiSummaryState _uiSummary;
  LocalDatabaseSummary _localDatabaseSummary;
  List<DeviceVitalRecord> _recentVitalRecords;
  List<DeviceMetricRecord> _recentMetricRecords;
  List<DeviceLocationRecord> _recentLocationRecords;
  List<DeviceStateRecord> _recentDeviceStateRecords;
  ServerSyncState _serverSyncState;
  AppUpdateState _appUpdateState;
  final String _appVersionLabel;
  LocationAccessSnapshot _locationAccess = const LocationAccessSnapshot(
    serviceEnabled: false,
    permissionGranted: false,
    backgroundGranted: false,
    deniedForever: false,
  );
  PlatformRuntimeSnapshot _platformRuntime =
      PlatformRuntimeSnapshot.fallback(platform: 'uninitialized');
  FlashMessage? _flash;
  Timer? _flashTimer;
  Timer? _watchRefreshTimer;
  Timer? _uploadTimer;
  Timer? _serverHealthTimer;
  Timer? _appUpdateTimer;
  Future<void>? _runtimeInitializationFuture;
  bool _isSyncingWard = false;
  bool _appUpdateInFlight = false;
  double _wardSyncProgress = 0;
  String _wardSyncStatus = 'Ожидание синхронизации.';

  static Future<String> _loadAppVersionLabel() async {
    try {
      final info = await PackageInfo.fromPlatform();
      final version = info.version.trim();
      final buildNumber = info.buildNumber.trim();
      if (version.isEmpty && buildNumber.isEmpty) {
        return 'v?';
      }
      if (buildNumber.isEmpty) {
        return 'v$version';
      }
      if (version.isEmpty) {
        return 'build $buildNumber';
      }
      return 'v$version+$buildNumber';
    } catch (error, stackTrace) {
      runtimeLog(
        'app',
        'Failed to load package version.',
        error: error,
        stackTrace: stackTrace,
      );
      return 'v?';
    }
  }

  static Future<AppController> bootstrap() async {
    _bootLog('controller.bootstrap: start');
    const deviceLab = DeviceLabService();
    const deviceScanService = DeviceScanService();
    const platformBridgeService = PlatformBridgeService();
    final browserNotificationService = createBrowserNotificationService();
    const locationCaptureService = LocationCaptureService();
    final gpsPolicyService = GpsPolicyService();
    final storageBootstrap = await StorageLayer.bootstrap();
    _bootLog('controller.bootstrap: storage bootstrap complete');
    final prefsState = storageBootstrap.uiState.prefsState;
    final loadedRuntime = storageBootstrap.uiState.deviceRuntime;
    final uiSummary = storageBootstrap.uiState.uiSummary;
    final appVersionLabel = await _loadAppVersionLabel();
    final deviceRuntime = loadedRuntime.copyWith(
      permissionGrants: <String, bool>{
        ...deviceLab.defaultPermissionGrants,
        ...loadedRuntime.permissionGrants,
      },
    );

    final controller = AppController._(
      deviceLab: deviceLab,
      deviceScanService: deviceScanService,
      platformBridgeService: platformBridgeService,
      browserNotificationService: browserNotificationService,
      storageContext: storageBootstrap.context,
      locationCaptureService: locationCaptureService,
      gpsPolicyService: gpsPolicyService,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      uiSummary: uiSummary,
      localDatabaseSummary: storageBootstrap.localState.summary,
      recentVitalRecords: storageBootstrap.localState.recentVitalRecords,
      recentMetricRecords: storageBootstrap.localState.recentMetricRecords,
      recentLocationRecords: storageBootstrap.localState.recentLocationRecords,
      recentDeviceStateRecords:
          storageBootstrap.localState.recentDeviceStateRecords,
      serverSyncState: storageBootstrap.uiState.serverSyncState,
      appUpdateState: await AppUpdateService.loadStateForCurrentInstall(
        platformBridgeService: platformBridgeService,
      ),
      appVersionLabel: appVersionLabel,
    );
    _bootLog('controller.bootstrap: controller constructed');
    return controller;
  }

  AppPrefsState get prefsState => _prefsState;
  DeviceRuntimeState get deviceRuntime => _deviceRuntime;
  UiSummaryState get uiSummary => _uiSummary;
  ControlForm get controlForm => _prefsState.controlForm;
  TrustForm get trustForm => _prefsState.trustForm;
  AppSettings get settings => _prefsState.settings;
  List<Ward> get wards => _uiSummary.wards;
  String get selectedWardId => _uiSummary.selectedWardId;
  String get selectedAdapterId => _deviceRuntime.selectedAdapterId;
  PlatformRuntimeSnapshot get platformRuntime => _platformRuntime;
  LocationAccessSnapshot get locationAccess => _locationAccess;
  FlashMessage? get flash => _flash;
  LocalDatabaseSummary get localDatabaseSummary => _localDatabaseSummary;
  List<DeviceVitalRecord> get recentVitalRecords => _recentVitalRecords;
  List<DeviceMetricRecord> get recentMetricRecords => _recentMetricRecords;
  List<DeviceLocationRecord> get recentLocationRecords =>
      _recentLocationRecords;
  List<DeviceStateRecord> get recentDeviceStateRecords =>
      _recentDeviceStateRecords;
  ServerSyncState get serverSyncState => _serverSyncState;
  AppUpdateState get appUpdateState => _appUpdateState;
  String get appVersionLabel => _appVersionLabel;
  String get appVersionBadgeLabel {
    if (_appUpdateState.status == 'downloading') {
      return '$_appVersionLabel -> ${_appUpdateState.downloadProgress}%';
    }
    if (_appUpdateState.needsInstallPermission) {
      return '$_appVersionLabel -> APK permission';
    }
    if (_appUpdateState.installNotCompleted) {
      return '$_appVersionLabel -> install failed';
    }
    if (_appUpdateState.awaitingInstallConfirmation) {
      return '$_appVersionLabel -> installer';
    }
    if (_appUpdateState.updateAvailable &&
        _appUpdateState.latestVersionCode > 0) {
      return '$_appVersionLabel -> ${_appUpdateState.latestVersionLabel}';
    }
    return _appVersionLabel;
  }

  bool get showServerUnavailableBadge => !_serverSyncState.serverAvailable;
  String get serverUnavailableLabel {
    final checkedAt = formatTimestampLabel(
      _serverSyncState.lastReachabilityAtIso,
    );
    return checkedAt.trim().isEmpty
        ? 'Сервер недоступен'
        : 'Сервер недоступен · $checkedAt';
  }

  String get lastSuccessfulServerSyncIso => WatchDiagnostics.latestIso(<String>[
        _serverSyncState.lastSuccessfulUploadAtIso,
        _serverSyncState.lastUploadAtIso,
        _serverSyncState.lastPolicyFetchAtIso,
        _serverSyncState.lastBootstrapAtIso,
        _serverSyncState.lastReachabilityAtIso,
      ]);

  DeviceVitalRecord? get latestVitalRecord =>
      _recentVitalRecords.isEmpty ? null : _recentVitalRecords.first;
  DeviceLocationRecord? get latestLocationRecord =>
      _recentLocationRecords.isEmpty ? null : _recentLocationRecords.first;
  DeviceMetricRecord? get latestMetricRecord =>
      _recentMetricRecords.isEmpty ? null : _recentMetricRecords.first;
  DeviceStateRecord? get latestDeviceStateRecord =>
      _recentDeviceStateRecords.isEmpty
          ? null
          : _recentDeviceStateRecords.first;
  List<ConnectorAdapter> get adapters => ConnectorRegistry.items;
  List<DebugHostDevice> get hostDevices => _deviceLab.hostDevices;
  DebugPlatform get currentPlatform {
    if (kIsWeb) {
      return DebugPlatform.android;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => DebugPlatform.ios,
      _ => DebugPlatform.android,
    };
  }

  String get currentPlatformLabel => kIsWeb
      ? 'Web'
      : currentPlatform == DebugPlatform.ios
          ? 'iOS'
          : 'Android';

  List<DebugHostDevice> get hostRuntimeDevices => hostDevices
      .where(
        (item) =>
            item.platform == currentPlatform ||
            item.platform == DebugPlatform.shared,
      )
      .toList(growable: false);

  Ward get selectedWard => _uiSummary.selectedWard;
  List<DeviceBinding> get connectedDevices => deviceRuntime.connectedDevices;
  List<DeviceBinding> get realConnectedDevices => connectedDevices
      .where((item) => !item.isTestDevice)
      .toList(growable: false);
  bool get hasConnectedDevices => connectedDevices.isNotEmpty;
  bool get hasRealConnectedDevices => realConnectedDevices.isNotEmpty;
  DeviceBinding? get activeDevice {
    final activeId = deviceRuntime.activeDeviceId;
    if (activeId != null && activeId.isNotEmpty) {
      for (final device in connectedDevices) {
        if (device.deviceId == activeId) {
          return device;
        }
      }
    }
    final current = deviceRuntime.deviceBinding;
    if (current != null) {
      return current;
    }
    return connectedDevices.isEmpty ? null : connectedDevices.first;
  }

  DeviceBinding? get deviceBinding => activeDevice;
  bool get hasActiveRuntimeData => hasRuntimeDataFor(activeDevice);
  String get currentWardStorageId => resolveCanonicalWardId(
        selectedWardId: _uiSummary.selectedWardId,
        activeDeviceId: activeDevice?.deviceId,
      );
  bool get hasFreshRuntimeHeartbeat =>
      _platformRuntime.runtimeServiceActive &&
      !TimeHelper.isIsoOlderThanMinutes(
        _platformRuntime.runtimeServiceHeartbeatAtIso,
        2,
      );
  bool get headlessRuntimeOwnsCollection =>
      !kIsWeb && _platformRuntime.isAndroid && hasFreshRuntimeHeartbeat;
  String get runtimeServiceCollectionLabel {
    if (!platformRuntime.runtimeServiceActive) {
      return 'service off';
    }
    if (!hasFreshRuntimeHeartbeat) {
      return 'service stale';
    }
    return 'service active';
  }

  bool hasRuntimeDataFor(DeviceBinding? device) {
    if (device == null) {
      return false;
    }

    final wardId = currentWardStorageId;
    final deviceId = device.deviceId;
    final hasLocalVitals = _recentVitalRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    final hasLocalMetrics = _recentMetricRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    final hasLocalLocations = _recentLocationRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    final hasLocalDeviceState = _recentDeviceStateRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    return hasLocalVitals ||
        hasLocalMetrics ||
        hasLocalLocations ||
        hasLocalDeviceState ||
        (device.lastSyncAtIso?.trim().isNotEmpty ?? false);
  }

  DebugWatchDevice? get knownWatchProfile {
    final model = activeDevice?.watchModel ?? prefsState.controlForm.watchModel;
    return _deviceLab.watchByModel(model);
  }

  bool get isSyncingWard => _isSyncingWard;
  double get wardSyncProgress => _wardSyncProgress;
  String get wardSyncStatus => _wardSyncStatus;
  bool get hasPersistedVitals => _localDatabaseSummary.vitalCount > 0;
  bool get hasPersistedMetrics => _localDatabaseSummary.metricCount > 0;
  bool get hasPersistedLocations => _localDatabaseSummary.locationCount > 0;
  bool get isViewerOnlyMode => kIsWeb;
  bool get isBluetoothEnabled => _platformRuntime.bluetoothEnabled;
  bool get areNotificationsEnabled => _platformRuntime.notificationsEnabled;
  bool get hasBlockingPermissions => blockingPermissions.isNotEmpty;
  bool get hasPermissionAttentionItems => permissionAttentionItems.isNotEmpty;
  int get permissionAttentionCount => permissionAttentionItems.length;
  List<AppPermissionState> get permissionAttentionItems =>
      currentFlowPermissions
          .where(_permissionNeedsAttention)
          .toList(growable: false);
  bool get hasRealVitals => latestVitalRecord != null;
  bool get hasRealMetrics => latestMetricRecord != null;
  bool get hasRealLocations => latestLocationRecord != null;
  bool get hasRealDeviceState => latestDeviceStateRecord != null;
  String get latestMeasuredLabel => _formatRuntimeLabel(
        latestVitalRecord?.measuredAtIso ?? latestMetricRecord?.measuredAtIso,
      );
  String get latestReceivedLabel => _formatRuntimeLabel(
        latestVitalRecord?.receivedAtIso ?? latestMetricRecord?.receivedAtIso,
      );
  String get latestSyncedLabel => _formatRuntimeLabel(
      latestDeviceStateRecord?.recordedAtIso ?? activeDevice?.lastSyncAtIso);
  String get latestLocationMeasuredLabel =>
      _formatRuntimeLabel(latestLocationRecord?.measuredAtIso);
  String get latestLocationReceivedLabel =>
      _formatRuntimeLabel(latestLocationRecord?.receivedAtIso);
  String get latestDeviceReceivedLabel =>
      _formatRuntimeLabel(latestDeviceStateRecord?.receivedAtIso);
  String get latestLocationQualityLabel {
    final location = latestLocationRecord;
    if (location == null) {
      return 'нет точки';
    }
    if (location.accuracyM <= settings.gpsAccuracyTargetM) {
      return 'точность хорошая';
    }
    if (location.accuracyM <= settings.gpsAccuracyTargetM * 2) {
      return 'точность средняя';
    }
    return 'точность плохая';
  }

  String get nextGpsCheckLabel =>
      _nextDueLabel(latestLocationRecord?.measuredAtIso, _gpsDueSeconds);
  String get gpsRetryStateLabel {
    final latest = latestLocationRecord;
    if (latest == null) {
      return 'ещё нет точки, ждём первый capture';
    }
    if (latest.accuracyM > settings.gpsAccuracyTargetM) {
      return 'poor accuracy retry активен: повтор через ${max(1, settings.gpsRetryPoorAccuracySeconds)} сек';
    }
    return 'retry idle, работаем по обычному интервалу ${max(1, settings.gpsIntervalSeconds)} сек';
  }

  String get nextRuntimeSyncLabel => _nextDueLabel(
        latestDeviceStateRecord?.recordedAtIso ?? activeDevice?.lastSyncAtIso,
        max(1, settings.latestSyncSeconds),
      );
  String get localQueueStatusLabel =>
      'vitals ${localDatabaseSummary.pendingVitalCount} · metrics ${localDatabaseSummary.pendingMetricCount} · GPS ${localDatabaseSummary.pendingLocationCount} · device ${localDatabaseSummary.pendingDeviceStateCount}';
  bool get isSelectedDataStale =>
      _isIsoOlderThan(_freshnessReferenceIso, settings.latestSyncSeconds);
  bool get needsManualSync =>
      activeDevice != null &&
      ((!hasRealVitals && !hasRealMetrics) || isSelectedDataStale);
  String get activeDeviceConnectionLabel {
    final device = activeDevice;
    if (device == null) {
      return 'не подключено';
    }
    if (device.isConnected && !needsManualSync) {
      return 'подключено';
    }
    if (device.companionApp.trim().isNotEmpty && needsManualSync) {
      return 'открыть ${device.companionApp}';
    }
    if (device.isConnected) {
      return 'подключено, ждём sync';
    }
    return 'не подключено';
  }

  WatchIntegrationSummary get watchIntegrationSummary =>
      WatchDiagnostics.build(_watchDiagnosticsContext);

  List<WatchIntegrationCheck> get watchIntegrationChecks =>
      watchIntegrationSummary.checks;

  WatchDiagnosticsContext get _watchDiagnosticsContext =>
      WatchDiagnosticsContext(
        activeDevice: activeDevice,
        selectedAdapterId: selectedAdapterId,
        permissionAttentionItems: permissionAttentionItems,
        healthConnectPermissionsGranted: healthConnectPermissionsGranted,
        missingHealthConnectPermissions: missingHealthConnectPermissions,
        hasHealthConnectAvailable: hasHealthConnectAvailable,
        hasHealthConnectPacket: hasHealthConnectPacket,
        healthConnectStatusMessage: healthConnectStatusMessage,
        healthConnectStatusLabel: healthConnectStatusLabel,
        currentWardStorageId: currentWardStorageId,
        recentDeviceStateRecords: _recentDeviceStateRecords,
        recentVitalRecords: _recentVitalRecords,
        recentMetricRecords: _recentMetricRecords,
        localDatabaseSummary: localDatabaseSummary,
        serverSyncState: _serverSyncState,
        uploadEnabled: settings.uploadEnabled,
        latestSyncSeconds: settings.latestSyncSeconds,
        localQueueStatusLabel: localQueueStatusLabel,
        serverUnavailableLabel: serverUnavailableLabel,
        lastSuccessfulServerSyncIso: lastSuccessfulServerSyncIso,
        formatTimestampLabel: formatTimestampLabel,
      );

  Future<void> runWatchIntegrationCheck() async {
    if (_isSyncingWard) {
      return;
    }
    setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Запускаю автопроверку часов: scan, подключение, sync и upload.',
      ),
    );
    await refreshSystemPermissionState(
      notify: false,
      resolveHealthConnectPermissions: true,
    );
    await autoCheckWatchLayers();
    if (activeDevice == null &&
        currentPlatform == DebugPlatform.android &&
        hasHealthConnectAvailable) {
      await refreshSelectedWard();
    }
    await refreshServerSyncNow();
    await _refreshLocalDatabaseState();

    final summary = watchIntegrationSummary;
    final tone = summary.failedCount > 0
        ? FlashTone.danger
        : summary.warningCount > 0 || summary.pendingCount > 0
            ? FlashTone.info
            : FlashTone.success;
    setFlash(
      FlashMessage(
        tone: tone,
        text:
            'Проверка завершена: ${summary.statusLabel}. Ошибки ${summary.failedCount}, ожидание ${summary.pendingCount}, предупреждения ${summary.warningCount}.',
      ),
    );
  }

  String get staleDataTitle {
    if (activeDevice == null) {
      return 'Нет подключённого устройства';
    }
    if (!hasRealVitals && !hasRealLocations) {
      if (hasRealMetrics) {
        return 'Последние метрики часов уже пришли';
      }
      return 'Живые данные ещё не получены';
    }
    return 'Данные нужно освежить';
  }

  String get staleDataMessage {
    final device = activeDevice;
    if (device == null) {
      return 'Сначала добавь реальные часы и выполни первый sync.';
    }
    if (!hasRealVitals && !hasRealLocations) {
      if (hasRealMetrics) {
        return 'Health Connect уже дал metric-пакет, но pulse/SpO2 или GPS ещё не обновились. При необходимости открой companion app и повтори sync.';
      }
      final app = device.companionApp.trim();
      return app.isEmpty
          ? 'Устройство уже добавлено, но первый локальный пакет ещё не пришёл. Проверь Bluetooth и запусти ручной sync.'
          : 'Устройство уже добавлено, но первый локальный пакет ещё не пришёл. Открой $app, дождись connected и затем запроси sync.';
    }
    final app = device.companionApp.trim();
    return app.isEmpty
        ? 'Последние данные старше целевого окна. Проверь Bluetooth и запроси sync вручную.'
        : 'Последние данные старше целевого окна. Открой $app, дождись connected и затем запроси sync вручную.';
  }

  String get collectorModeLabel {
    if (kIsWeb) {
      return 'web gps collector';
    }
    return activeDevice == null
        ? 'L1+L2 collector ожидает первое устройство'
        : 'L1 system + L2 BLE collector активны';
  }

  String get cacheStatus => kIsWeb
      ? 'SharedPreferences/browser storage: настройки, onboarding, локальные vitals, metric records, GPS и device trail.'
      : 'SharedPreferences: настройки, onboarding, active ids и короткие UI-флаги. SQLite: локальные vitals, metric records, GPS и device trail.';

  bool get hasHealthConnectAvailable => _platformRuntime.healthConnectAvailable;
  bool get hasHealthConnectInstalled => _platformRuntime.healthConnectInstalled;
  bool get healthConnectSettingsAvailable =>
      _platformRuntime.healthConnectSettingsAvailable;
  bool get healthConnectManageAccessAvailable =>
      _platformRuntime.healthConnectManageAccessAvailable;
  bool get healthConnectPermissionsGranted =>
      _platformRuntime.healthConnectPermissionsGranted;
  bool get healthConnectProviderUpdateRequired =>
      _platformRuntime.healthConnectProviderUpdateRequired;
  bool get healthConnectPermissionRequestAvailable =>
      _platformRuntime.healthConnectPermissionRequestAvailable;
  bool get healthConnectManualPermissionMode =>
      _platformRuntime.healthConnectManualPermissionMode;
  String? get healthConnectUnsupportedReason =>
      _platformRuntime.healthConnectUnsupportedReason;
  List<String> get missingHealthConnectPermissions =>
      _platformRuntime.missingHealthConnectPermissions;
  bool get canRequestHealthConnectPermissions =>
      _platformRuntime.isAndroid &&
      hasHealthConnectAvailable &&
      healthConnectPermissionRequestAvailable &&
      (!healthConnectPermissionsGranted ||
          missingHealthConnectPermissions.isNotEmpty);

  String get healthConnectMissingPermissionsLabel =>
      missingHealthConnectPermissions
          .map(_formatHealthConnectPermission)
          .join(', ');

  String get healthConnectStatusLabel {
    if (!_platformRuntime.isAndroid) {
      return 'n/a';
    }
    if (healthConnectProviderUpdateRequired) {
      return 'update required';
    }
    if (!hasHealthConnectInstalled) {
      return 'not installed';
    }
    if (healthConnectManualPermissionMode) {
      return 'manual only';
    }
    if (!hasHealthConnectAvailable) {
      return 'unavailable';
    }
    if (!healthConnectPermissionsGranted) {
      return 'no access';
    }
    if (missingHealthConnectPermissions.isNotEmpty) {
      return 'partial access';
    }
    return hasHealthConnectPacket ? 'reading data' : 'ready';
  }

  String get healthConnectPermissionLabel {
    if (!_platformRuntime.isAndroid) {
      return 'n/a';
    }
    if (healthConnectProviderUpdateRequired) {
      return 'provider update';
    }
    if (!hasHealthConnectInstalled) {
      return 'not installed';
    }
    if (healthConnectManualPermissionMode) {
      return 'manual mode';
    }
    if (!hasHealthConnectAvailable) {
      return 'runtime off';
    }
    if (!healthConnectPermissionRequestAvailable) {
      return 'settings only';
    }
    if (healthConnectPermissionsGranted &&
        missingHealthConnectPermissions.isNotEmpty) {
      return '${missingHealthConnectPermissions.length} missing';
    }
    return healthConnectPermissionsGranted
        ? 'all read-permissions granted'
        : '${missingHealthConnectPermissions.length} missing';
  }

  String get healthConnectStatusMessage {
    if (!_platformRuntime.isAndroid) {
      return 'Проверка Health Connect актуальна только для Android.';
    }

    final device = activeDevice;
    final identity =
        '${device?.watchModel ?? ''} ${device?.bluetoothName ?? ''} ${device?.companionApp ?? ''}'
            .toLowerCase();
    final xiaomiFlow = identity.contains('redmi') ||
        identity.contains('xiaomi') ||
        identity.contains('mi watch') ||
        identity.contains('mi fit') ||
        identity.contains('mi fitness');
    final haylouFlow = identity.contains('haylou') ||
        identity.contains('yingsheng') ||
        identity.contains('liesheng') ||
        identity.contains('gloryfit');

    if (healthConnectProviderUpdateRequired) {
      return 'Health Connect требует установки или обновления provider. Открой Health Connect, заверши onboarding и затем повтори выдачу read-доступов.';
    }

    if (!hasHealthConnectInstalled) {
      if (xiaomiFlow) {
        return 'Health Connect не установлен. Для Xiaomi / Redmi / Mi Fitness это основной системный канал, через который companion app должен отдавать данные.';
      }
      if (haylouFlow) {
        return 'Health Connect не установлен. Для Haylou Fun это L1-канал только после включения экспорта в companion app.';
      }
      return 'Health Connect не установлен в системе. Для Android health-layer без него данные не будут доступны.';
    }

    if (healthConnectManualPermissionMode) {
      return healthConnectUnsupportedReason ??
          'Health Connect установлен, но на этой версии Android автоматический SDK-запрос отключён. Открой Health Connect вручную; L1-чтение через SDK не запускаем, чтобы не ловить зависание provider.';
    }

    if (!hasHealthConnectAvailable) {
      return 'Health Connect найден в системе, но текущий runtime ещё недоступен для чтения из приложения. Проверь provider и onboarding.';
    }

    if (!healthConnectPermissionRequestAvailable) {
      return 'Health Connect runtime доступен, но системный экран выдачи прав не найден. Открой Health Connect вручную и проверь Manage access.';
    }

    if (!healthConnectPermissionsGranted) {
      final missing = healthConnectMissingPermissionsLabel;
      return missing.isEmpty
          ? 'Health Connect доступен, но read-доступы нашему приложению ещё не выданы.'
          : 'Health Connect доступен, но нашему приложению ещё не выданы права на: $missing.';
    }

    if (missingHealthConnectPermissions.isNotEmpty) {
      return 'Health Connect подключён частично. Уже можно читать выданные типы данных; чтобы включить полный L1-поток, довыдай: $healthConnectMissingPermissionsLabel.';
    }

    if (hasHealthConnectPacket) {
      final source = latestHealthSourceLabel;
      return source == null
          ? 'Health Connect подключён и уже отдал первый пакет данных.'
          : 'Health Connect подключён и уже отдал пакет данных из источника: $source.';
    }

    if (xiaomiFlow) {
      return 'Health Connect подключён и read-доступы выданы. Теперь нужен реальный sync из Mi Fitness в Health Connect, после чего здесь появится первый пакет.';
    }
    if (haylouFlow) {
      return 'Health Connect подключён и read-доступы выданы. Для Haylou открой Haylou Fun -> third-party sync / Sync to Health Connect, выдай write-доступы Haylou Fun и обнови данные часов.';
    }
    return 'Health Connect подключён и read-доступы выданы. Ждём первый пакет записей из системного health layer.';
  }

  String get healthConnectPermissionMessage {
    if (!_platformRuntime.isAndroid) {
      return 'Проверка прав Health Connect актуальна только для Android.';
    }

    if (healthConnectProviderUpdateRequired) {
      return 'Сначала нужно установить или обновить provider Health Connect.';
    }

    if (!hasHealthConnectInstalled) {
      return 'Сначала нужно установить Health Connect, затем выдать нашему приложению read-доступы.';
    }

    if (healthConnectManualPermissionMode) {
      return healthConnectUnsupportedReason ??
          'На этой версии Android Health Connect переведён в ручной режим: приложение открывает только настройки и не запускает SDK-запрос прав.';
    }

    if (!hasHealthConnectAvailable) {
      return 'Health Connect ещё не готов к выдаче прав на этом устройстве.';
    }

    if (!healthConnectPermissionRequestAvailable) {
      return 'Автоматический экран выдачи прав Health Connect недоступен. Открой Health Connect вручную.';
    }

    if (healthConnectPermissionsGranted &&
        missingHealthConnectPermissions.isNotEmpty) {
      return 'Read-доступы выданы частично. Не хватает: $healthConnectMissingPermissionsLabel.';
    }

    if (healthConnectPermissionsGranted) {
      return 'Выданы read-доступы к heart rate, SpO2 и steps.';
    }

    final missing = healthConnectMissingPermissionsLabel;
    return missing.isEmpty
        ? 'Read-доступы ещё не выданы.'
        : 'Не выданы права: $missing.';
  }

  int? get latestStepsValue {
    final record = latestMetricRecord;
    if (record == null || record.metricKey != 'steps') {
      return null;
    }
    return record.valueInt;
  }

  String? get latestHealthSourceLabel {
    final metricRecord = latestMetricRecord;
    if (metricRecord != null) {
      final metricLabel = metricRecord.sourceLabel.trim();
      if (metricLabel.isNotEmpty) {
        return metricLabel;
      }
      final metricPackageName = metricRecord.sourcePackageName.trim();
      if (metricPackageName.isNotEmpty) {
        return metricPackageName;
      }
    }
    final vitalRecord = latestVitalRecord;
    if (vitalRecord == null) {
      return null;
    }
    final vitalLabel = vitalRecord.sourceLabel.trim();
    if (vitalLabel.isNotEmpty) {
      return vitalLabel;
    }
    final vitalPackageName = vitalRecord.sourcePackageName.trim();
    return vitalPackageName.isEmpty ? null : vitalPackageName;
  }

  bool get hasHealthConnectPacket =>
      latestHealthSourceLabel != null || latestStepsValue != null;

  List<int> locationAccuracySeriesForSelectedWard({int fallbackLimit = 12}) {
    final wardId = currentWardStorageId;
    final deviceId = activeDevice?.deviceId ?? '';
    final points = _recentLocationRecords
        .where(
          (item) =>
              item.wardId == wardId &&
              (deviceId.isEmpty || item.deviceId == deviceId),
        )
        .map((item) => item.accuracyM.round())
        .take(fallbackLimit)
        .toList(growable: false)
        .reversed
        .toList(growable: false);
    return points;
  }

  List<RuntimeTimelineEntry> get recentTimelineEntries {
    final entries = <RuntimeTimelineEntry>[
      ..._recentVitalRecords.take(8).map(
            (item) => RuntimeTimelineEntry(
              kind: RuntimeTimelineKind.vital,
              title: formatVitalHeadline(item),
              subtitle: formatVitalDetail(item),
              measuredAtIso: item.measuredAtIso,
              receivedAtIso: item.receivedAtIso,
              qualityLabel: _vitalQualityLabel(item),
            ),
          ),
      ..._recentMetricRecords.take(8).map(
            (item) => RuntimeTimelineEntry(
              kind: RuntimeTimelineKind.metric,
              title: formatMetricHeadline(item),
              subtitle: formatMetricDetail(item),
              measuredAtIso: item.measuredAtIso,
              receivedAtIso: item.receivedAtIso,
            ),
          ),
      ..._recentLocationRecords.take(8).map(
            (item) => RuntimeTimelineEntry(
              kind: RuntimeTimelineKind.location,
              title: item.coordinateLabel,
              subtitle: item.provider,
              measuredAtIso: item.measuredAtIso,
              receivedAtIso: item.receivedAtIso,
              qualityLabel: 'accuracy ${item.accuracyM.toStringAsFixed(0)} м',
            ),
          ),
      ..._recentDeviceStateRecords.take(8).map(
            (item) => RuntimeTimelineEntry(
              kind: RuntimeTimelineKind.device,
              title: item.isConnected
                  ? 'Устройство подключено'
                  : 'Устройство offline',
              subtitle: item.syncState,
              measuredAtIso: item.recordedAtIso,
              receivedAtIso: item.receivedAtIso,
              qualityLabel: item.statusText,
            ),
          ),
    ];
    entries.sort((left, right) => right.sortIso.compareTo(left.sortIso));
    return entries.take(12).toList(growable: false);
  }

  String? get _freshnessReferenceIso =>
      latestVitalRecord?.measuredAtIso ??
      latestMetricRecord?.measuredAtIso ??
      latestDeviceStateRecord?.recordedAtIso ??
      latestLocationRecord?.measuredAtIso ??
      activeDevice?.lastSyncAtIso;

  bool _isIsoOlderThan(String? isoString, int seconds) {
    return TimeHelper.isIsoOlderThanSeconds(isoString, seconds);
  }

  int get _gpsDueSeconds {
    final latest = latestLocationRecord;
    if (latest == null) {
      return max(1, settings.gpsIntervalSeconds);
    }
    if (latest.accuracyM > settings.gpsAccuracyTargetM) {
      return max(1, settings.gpsRetryPoorAccuracySeconds);
    }
    return max(1, settings.gpsIntervalSeconds);
  }

  String _nextDueLabel(String? isoString, int seconds) {
    return TimeHelper.formatNextDueLabelSeconds(isoString, seconds);
  }

  String _formatRuntimeLabel(String? isoString) =>
      TimeHelper.formatTimestampLabel(isoString);

  String formatTimestampLabel(String? isoString) =>
      _formatRuntimeLabel(isoString);

  bool isPermissionGranted(String permissionId) {
    return PermissionsLayer.isPermissionGranted(
      _permissionsLayerContext,
      permissionId,
    );
  }

  AppPermissionState permissionStateForId(String permissionId) {
    return PermissionsLayer.permissionStateForId(
      _permissionsLayerContext,
      permissionId,
    );
  }

  List<AppPermissionState> permissionsForWatch(DebugWatchDevice watch) {
    return PermissionsLayer.permissionsForWatch(
        _permissionsLayerContext, watch);
  }

  List<AppPermissionState> get currentFlowPermissions {
    return PermissionsLayer.currentFlowPermissions(_permissionsLayerContext);
  }

  List<AppPermissionState> get blockingPermissions =>
      PermissionsLayer.blockingPermissions(_permissionsLayerContext);

  bool _permissionNeedsAttention(AppPermissionState permission) {
    final permissionId = permission.definition.id;
    if (permissionId == 'android.health_connect') {
      if (healthConnectManualPermissionMode ||
          !healthConnectPermissionRequestAvailable) {
        return false;
      }
      return !permission.granted || missingHealthConnectPermissions.isNotEmpty;
    }
    if (permissionId == 'android.background_location') {
      return !permission.granted;
    }
    if (permissionId == 'android.apk_install') {
      return settings.appUpdateAutoInstall && !permission.granted;
    }
    return permission.isBlocking;
  }

  PermissionsLayerContext get _permissionsLayerContext =>
      PermissionsLayerContext(
        deviceLab: _deviceLab,
        platformBridgeService: _platformBridgeService,
        browserNotificationService: _browserNotificationService,
        locationCaptureService: _locationCaptureService,
        readCurrentPlatform: () => currentPlatform,
        readSelectedAdapterId: () => deviceRuntime.selectedAdapterId,
        readPlatformRuntime: () => _platformRuntime,
        writePlatformRuntime: (runtime) {
          _platformRuntime = runtime;
        },
        readLocationAccess: () => _locationAccess,
        writeLocationAccess: (access) {
          _locationAccess = access;
        },
        readPermissionGrants: () => deviceRuntime.permissionGrants,
        writePermissionGrants: (grants) {
          _deviceRuntime = deviceRuntime.copyWith(permissionGrants: grants);
        },
        notify: _notify,
        persistState: AppControllerRuntime(this).persistStateImpl,
        commit: _commit,
        setFlash: setFlash,
        restartGpsPolicyLoop: _restartGpsPolicyLoop,
      );

  WatchLayerContext get _watchLayerContext => WatchLayerContext(
        deviceLab: _deviceLab,
        deviceScanService: _deviceScanService,
        platformBridgeService: _platformBridgeService,
        storageContext: _storageContext,
        readPrefsState: () => _prefsState,
        readCurrentPlatform: () => currentPlatform,
        readHealthConnectAvailable: () =>
            _platformRuntime.healthConnectAvailable,
        readConnectedDevices: () => connectedDevices,
        readActiveDevice: () => activeDevice,
        readSelectedWard: () => selectedWard,
        readCurrentWardStorageId: () => currentWardStorageId,
        readIsSyncingWard: () => _isSyncingWard,
        readLatestVitalRecord: () => latestVitalRecord,
        readRecentVitalRecords: () => _recentVitalRecords,
        readPulseSeries: () => pulseSeriesForSelectedWard(),
        applyConnectedDevice: _applyConnectedDevice,
        persistDeviceStateRecord: _persistDeviceStateRecord,
        refreshLocalDatabaseState: _refreshLocalDatabaseState,
        notificationsContext: _notificationsLayerContext,
        commit: _commit,
        setFlash: setFlash,
        replaceWard: _replaceWard,
        setWardSyncState: _setWardSyncState,
      );

  GpsLayerContext get _gpsLayerContext => GpsLayerContext(
        locationCaptureService: _locationCaptureService,
        gpsPolicyService: _gpsPolicyService,
        storageContext: _storageContext,
        readPrefsState: () => _prefsState,
        readSelectedWard: () => selectedWard,
        readActiveDevice: () => activeDevice,
        readCurrentWardStorageId: () => currentWardStorageId,
        readHeadlessRuntimeOwnsCollection: () => headlessRuntimeOwnsCollection,
        readLatestLocationRecord: () => latestLocationRecord,
        distanceFromLastLocationMeters:
            AppControllerRuntime(this).distanceFromLastLocationMetersImpl,
        syncLocationPermissionGrants:
            AppControllerRuntime(this).syncLocationPermissionGrantsImpl,
        refreshSystemPermissionState:
            AppControllerRuntime(this).refreshSystemPermissionStateImpl,
        refreshLocalDatabaseState: _refreshLocalDatabaseState,
        replaceWard: _replaceWard,
        notify: _notify,
        persistState: AppControllerRuntime(this).persistStateImpl,
        refreshPlatformRuntime: () async {
          _platformRuntime = await _platformBridgeService.inspectRuntime();
        },
        notificationsContext: _notificationsLayerContext,
      );

  NotificationsLayerContext get _notificationsLayerContext =>
      NotificationsLayerContext(
        platformBridgeService: _platformBridgeService,
        browserNotificationService: _browserNotificationService,
      );

  BootLayerContext get _bootLayerContext => BootLayerContext(
        platformBridgeService: _platformBridgeService,
        locationCaptureService: _locationCaptureService,
        gpsPolicyService: _gpsPolicyService,
        notificationsContext: _notificationsLayerContext,
        readSettings: () => _prefsState.settings,
        readHeadlessRuntimeOwnsCollection: () => headlessRuntimeOwnsCollection,
        formatTimestampLabel:
            AppControllerRuntime(this).formatTimestampLabelImpl,
        refreshActiveDeviceRuntimeState:
            AppControllerDevices(this).refreshActiveDeviceRuntimeState,
        refreshLocalDatabaseState:
            AppControllerRuntime(this).refreshLocalDatabaseStateImpl,
        tryAutoRefreshAfterResume:
            AppControllerRuntime(this).tryAutoRefreshAfterResume,
        runGpsPolicyTick: AppControllerRuntime(this).runGpsPolicyTickImpl,
      );

  ProfileLayerContext get _profileLayerContext => ProfileLayerContext(
        readPrefsState: () => _prefsState,
        writePrefsState: (nextState) {
          _prefsState = nextState;
        },
        restartCollectionLoops: _restartCollectionLoops,
        commit: _commit,
      );

  Future<void> addScannedDevice(DiscoveredDevice device) =>
      AppControllerDevices(this).addScannedDevice(device);

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) =>
      AppControllerDevices(this).pairDiscoveredDevice(device);

  Future<void> refreshActiveDeviceRuntimeState() =>
      AppControllerDevices(this).refreshActiveDeviceRuntimeState();

  Future<void> autoCheckWatchLayers() =>
      AppControllerDevices(this).autoCheckWatchLayers();

  Future<void> pairActiveDevice() =>
      AppControllerDevices(this).pairActiveDevice();

  Future<void> openActiveBleSession() =>
      AppControllerDevices(this).openActiveBleSession();

  Future<DeviceScanResult> startDeviceScan() =>
      AppControllerDevices(this).startDeviceScan();

  Future<void> openBluetoothSettings() =>
      AppControllerDevices(this).openBluetoothSettings();

  Future<void> refreshSelectedWard() =>
      AppControllerDevices(this).refreshSelectedWard();

  Future<void> startRuntimeInitialization() {
    return _runtimeInitializationFuture ??=
        AppControllerRuntime(this).initializeLocalRuntime();
  }

  Future<void> refreshSystemPermissionState({
    bool notify = true,
    bool resolveHealthConnectPermissions = false,
  }) =>
      AppControllerRuntime(this).refreshSystemPermissionStateImpl(
        notify: notify,
        resolveHealthConnectPermissions: resolveHealthConnectPermissions,
      );
  Future<AppPermissionActionOutcome> handlePermissionAction(
    String permissionId,
  ) =>
      AppControllerRuntime(this).handlePermissionActionImpl(permissionId);
  Future<AppPermissionActionOutcome> openAppSettings() =>
      AppControllerRuntime(this).openAppSettingsImpl();
  Future<AppPermissionActionOutcome> openInstallUnknownAppsSettings() =>
      AppControllerRuntime(this).openInstallUnknownAppsSettingsImpl();
  Future<AppPermissionActionOutcome> openLocationSettings() =>
      AppControllerRuntime(this).openLocationSettingsImpl();
  Future<AppPermissionActionOutcome> openHealthConnectSettings() =>
      AppControllerRuntime(this).openHealthConnectSettingsImpl();
  Future<AppPermissionActionOutcome> openHealthConnectManageAccess() =>
      AppControllerRuntime(this).openHealthConnectManageAccessImpl();
  Future<bool> hasShownPermissionCenter() =>
      StorageLayer.hasShownPermissionCenter();
  Future<void> markPermissionCenterShown() =>
      StorageLayer.markPermissionCenterShown();
  Future<void> onAppLifecycleChanged(AppLifecycleState state) =>
      AppControllerRuntime(this).onAppLifecycleChangedImpl(state);

  void setFlash(FlashMessage? message) {
    _flashTimer?.cancel();
    _flash = message;
    if (message != null) {
      _flashTimer = Timer(const Duration(milliseconds: 2600), () {
        _flash = null;
        notifyListeners();
      });
    }
    notifyListeners();
  }

  void _notify() {
    notifyListeners();
  }

  void updateControlForm(ControlForm next) {
    ProfileLayer.updateControlForm(_profileLayerContext, next);
  }

  void updateTrustForm(TrustForm next) {
    ProfileLayer.updateTrustForm(_profileLayerContext, next);
  }

  void updateSettings(AppSettings next) {
    ProfileLayer.updateSettings(_profileLayerContext, next);
  }

  Future<void> checkServerConnection() =>
      AppControllerRuntime(this).checkServerConnectionImpl();

  Future<void> refreshServerReachability() =>
      AppControllerRuntime(this).refreshServerReachabilityImpl();

  Future<void> refreshServerSyncNow() =>
      AppControllerRuntime(this).refreshServerSyncNowImpl();

  Future<void> checkAppUpdate({bool force = true}) =>
      AppControllerRuntime(this).checkAppUpdateImpl(force: force);

  Future<void> installAppUpdate() =>
      AppControllerRuntime(this).installAppUpdateImpl();

  Future<void> cancelAppUpdate() =>
      AppControllerRuntime(this).cancelAppUpdateImpl();

  List<int> pulseSeriesForSelectedWard() {
    final wardId = currentWardStorageId;
    final deviceId = activeDevice?.deviceId ?? '';
    final points = _recentVitalRecords
        .where(
          (item) =>
              item.wardId == wardId &&
              (deviceId.isEmpty || item.deviceId == deviceId) &&
              item.pulse > 0,
        )
        .map((item) => item.pulse)
        .take(12)
        .toList(growable: false)
        .reversed
        .toList(growable: false);
    if (points.isEmpty) {
      return const <int>[];
    }
    return points;
  }

  String formatVitalHeadline(DeviceVitalRecord record) {
    final metrics = <String>[];
    if (record.pulse > 0) {
      metrics.add('Pulse ${record.pulse} bpm');
    }
    if (record.spo2 > 0) {
      metrics.add('SpO2 ${record.spo2}%');
    }
    return metrics.isEmpty
        ? 'Health-измерение без метрик'
        : metrics.join(' · ');
  }

  String formatVitalDetail(DeviceVitalRecord record) {
    final parts = <String>[
      formatTimestampLabel(record.measuredAtIso),
    ];
    if (record.batteryPct > 0) {
      parts.add('battery ${record.batteryPct}%');
    }
    final source = record.sourceLabel.trim().isNotEmpty
        ? record.sourceLabel.trim()
        : record.sourcePackageName.trim();
    if (source.isNotEmpty) {
      parts.add(source);
    }
    parts.add(record.sourceAdapterId);
    return parts.join(' · ');
  }

  String? _vitalQualityLabel(DeviceVitalRecord record) {
    return null;
  }

  String formatMetricHeadline(DeviceMetricRecord record) {
    final value =
        record.valueInt?.toString() ?? record.valueDouble?.toStringAsFixed(2);
    final suffix = record.unit.isEmpty ? '' : ' ${record.unit}';
    return '${record.metricKey} ${value ?? '?'}$suffix';
  }

  String formatMetricDetail(DeviceMetricRecord record) {
    final parts = <String>[
      formatTimestampLabel(record.measuredAtIso),
    ];
    if (record.windowStartIso?.isNotEmpty == true &&
        record.windowEndIso?.isNotEmpty == true) {
      parts.add(
        'окно ${formatTimestampLabel(record.windowStartIso)} → ${formatTimestampLabel(record.windowEndIso)}',
      );
    }
    final source = record.sourceLabel.trim().isNotEmpty
        ? record.sourceLabel.trim()
        : record.sourcePackageName.trim();
    if (source.isNotEmpty) {
      parts.add(source);
    }
    parts.add(record.sourceAdapterId);
    return parts.join(' · ');
  }

  String _formatHealthConnectPermission(String permissionId) {
    if (permissionId.endsWith('READ_HEART_RATE')) {
      return 'heart rate';
    }
    if (permissionId.endsWith('READ_OXYGEN_SATURATION')) {
      return 'SpO2';
    }
    if (permissionId.endsWith('READ_STEPS')) {
      return 'steps';
    }
    if (permissionId.endsWith('READ_ACTIVE_CALORIES_BURNED')) {
      return 'active calories';
    }
    if (permissionId.endsWith('READ_TOTAL_CALORIES_BURNED')) {
      return 'total calories';
    }
    if (permissionId.endsWith('READ_HEALTH_DATA_IN_BACKGROUND')) {
      return 'background health read';
    }
    return permissionId;
  }

  void _restartGpsPolicyLoop() =>
      AppControllerRuntime(this).restartGpsPolicyLoopImpl();
  void _restartCollectionLoops() =>
      AppControllerRuntime(this).restartCollectionLoopsImpl();

  Future<void> _refreshLocalDatabaseState() =>
      AppControllerRuntime(this).refreshLocalDatabaseStateImpl();

  void _applyConnectedDevice(
    DeviceBinding binding, {
    bool shouldNotify = true,
  }) =>
      AppControllerRuntime(this).applyConnectedDeviceImpl(
        binding,
        shouldNotify: shouldNotify,
      );

  void _replaceWard(Ward nextWard) =>
      AppControllerRuntime(this).replaceWardImpl(nextWard);

  void _setWardSyncState({
    required bool syncing,
    required double progress,
    required String status,
  }) =>
      AppControllerRuntime(this).setWardSyncStateImpl(
        syncing: syncing,
        progress: progress,
        status: status,
      );

  void _commit(String message, {FlashTone tone = FlashTone.success}) =>
      AppControllerRuntime(this).commitStateImpl(message, tone: tone);

  @override
  void dispose() {
    _flashTimer?.cancel();
    _watchRefreshTimer?.cancel();
    _uploadTimer?.cancel();
    _serverHealthTimer?.cancel();
    _gpsPolicyService.stop();
    super.dispose();
  }
}

enum RuntimeTimelineKind { vital, metric, location, device }

class RuntimeTimelineEntry {
  const RuntimeTimelineEntry({
    required this.kind,
    required this.title,
    required this.subtitle,
    required this.measuredAtIso,
    required this.receivedAtIso,
    this.qualityLabel,
  });

  final RuntimeTimelineKind kind;
  final String title;
  final String subtitle;
  final String measuredAtIso;
  final String receivedAtIso;
  final String? qualityLabel;

  String get sortIso =>
      receivedAtIso.isNotEmpty ? receivedAtIso : measuredAtIso;
}
