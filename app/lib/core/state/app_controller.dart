import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../helpers/time_helper.dart';
import '../models/app_permission.dart';
import '../models/discovered_device.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/ward.dart';
import '../layers/boot_layer.dart';
import '../layers/gps_layer.dart';
import '../layers/notifications_layer.dart';
import '../layers/permissions_layer.dart';
import '../layers/profile_layer.dart';
import '../layers/storage_layer.dart';
import '../layers/watch_layer.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/gps_policy_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import '../sync/connector_adapter.dart';

part 'app_controller_devices.dart';
part 'app_controller_runtime.dart';

class AppController extends ChangeNotifier {
  AppController._({
    required DeviceLabService deviceLab,
    required DeviceScanService deviceScanService,
    required PlatformBridgeService platformBridgeService,
    required StorageLayerContext storageContext,
    required LocationCaptureService locationCaptureService,
    required GpsPolicyService gpsPolicyService,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required UiSummaryState uiSummary,
    required LocalDatabaseSummary localDatabaseSummary,
    required List<DeviceVitalRecord> recentVitalRecords,
    required List<DeviceLocationRecord> recentLocationRecords,
    required List<DeviceStateRecord> recentDeviceStateRecords,
  })  : _storageContext = storageContext,
        _locationCaptureService = locationCaptureService,
        _platformBridgeService = platformBridgeService,
        _deviceLab = deviceLab,
        _deviceScanService = deviceScanService,
        _gpsPolicyService = gpsPolicyService,
        _prefsState = prefsState,
        _deviceRuntime = deviceRuntime,
        _uiSummary = uiSummary,
        _localDatabaseSummary = localDatabaseSummary,
        _recentVitalRecords = recentVitalRecords,
        _recentLocationRecords = recentLocationRecords,
        _recentDeviceStateRecords = recentDeviceStateRecords;

  final StorageLayerContext _storageContext;
  final LocationCaptureService _locationCaptureService;
  final PlatformBridgeService _platformBridgeService;
  final DeviceLabService _deviceLab;
  final DeviceScanService _deviceScanService;
  final GpsPolicyService _gpsPolicyService;

  AppPrefsState _prefsState;
  DeviceRuntimeState _deviceRuntime;
  UiSummaryState _uiSummary;
  LocalDatabaseSummary _localDatabaseSummary;
  List<DeviceVitalRecord> _recentVitalRecords;
  List<DeviceLocationRecord> _recentLocationRecords;
  List<DeviceStateRecord> _recentDeviceStateRecords;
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
  bool _isSyncingWard = false;
  double _wardSyncProgress = 0;
  String _wardSyncStatus = 'Ожидание синхронизации.';

  static Future<AppController> bootstrap() async {
    const deviceLab = DeviceLabService();
    const deviceScanService = DeviceScanService();
    const platformBridgeService = PlatformBridgeService();
    const locationCaptureService = LocationCaptureService();
    final gpsPolicyService = GpsPolicyService();
    final storageBootstrap = await StorageLayer.bootstrap();
    final prefsState = storageBootstrap.uiState.prefsState;
    final loadedRuntime = storageBootstrap.uiState.deviceRuntime;
    final uiSummary = storageBootstrap.uiState.uiSummary;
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
      storageContext: storageBootstrap.context,
      locationCaptureService: locationCaptureService,
      gpsPolicyService: gpsPolicyService,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      uiSummary: uiSummary,
      localDatabaseSummary: storageBootstrap.localState.summary,
      recentVitalRecords: storageBootstrap.localState.recentVitalRecords,
      recentLocationRecords: storageBootstrap.localState.recentLocationRecords,
      recentDeviceStateRecords:
          storageBootstrap.localState.recentDeviceStateRecords,
    );

    await controller._initializeLocalRuntime();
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
  List<DeviceLocationRecord> get recentLocationRecords =>
      _recentLocationRecords;
  List<DeviceStateRecord> get recentDeviceStateRecords =>
      _recentDeviceStateRecords;
  DeviceVitalRecord? get latestVitalRecord =>
      _recentVitalRecords.isEmpty ? null : _recentVitalRecords.first;
  DeviceLocationRecord? get latestLocationRecord =>
      _recentLocationRecords.isEmpty ? null : _recentLocationRecords.first;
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

  String get currentPlatformLabel =>
      currentPlatform == DebugPlatform.ios ? 'iOS' : 'Android';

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
  bool get headlessRuntimeOwnsCollection =>
      !kIsWeb &&
      _platformRuntime.isAndroid &&
      _platformRuntime.runtimeServiceActive;

  bool hasRuntimeDataFor(DeviceBinding? device) {
    if (device == null) {
      return false;
    }

    if (device.isTestDevice) {
      return isDemoModeEnabled;
    }

    final wardId = currentWardStorageId;
    final deviceId = device.deviceId;
    final hasLocalVitals = _recentVitalRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    final hasLocalLocations = _recentLocationRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    final hasLocalDeviceState = _recentDeviceStateRecords.any(
      (item) => item.wardId == wardId && item.deviceId == deviceId,
    );
    return hasLocalVitals ||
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
  bool get canAddTestDevice => kDebugMode && isDemoModeEnabled;
  bool get hasPersistedVitals => _localDatabaseSummary.vitalCount > 0;
  bool get hasPersistedLocations => _localDatabaseSummary.locationCount > 0;
  bool get isViewerOnlyMode => kIsWeb;
  bool get isBluetoothEnabled => _platformRuntime.bluetoothEnabled;
  bool get areNotificationsEnabled => _platformRuntime.notificationsEnabled;
  bool get hasBlockingPermissions => blockingPermissions.isNotEmpty;
  bool get isDemoModeEnabled => prefsState.settings.allowDemoData;
  bool get hasRealVitals => latestVitalRecord != null;
  bool get hasRealLocations => latestLocationRecord != null;
  bool get hasRealDeviceState => latestDeviceStateRecord != null;
  String get latestMeasuredLabel =>
      _formatRuntimeLabel(latestVitalRecord?.measuredAtIso);
  String get latestReceivedLabel =>
      _formatRuntimeLabel(latestVitalRecord?.receivedAtIso);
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
      _nextDueLabel(latestLocationRecord?.measuredAtIso, _gpsDueMinutes);
  String get gpsRetryStateLabel {
    final latest = latestLocationRecord;
    if (latest == null) {
      return 'ещё нет точки, ждём первый capture';
    }
    if (latest.accuracyM > settings.gpsAccuracyTargetM) {
      return 'poor accuracy retry активен: повтор через ${max(1, settings.gpsRetryPoorAccuracyMinutes)} мин';
    }
    return 'retry idle, работаем по обычному интервалу ${max(1, settings.gpsIntervalMinutes)} мин';
  }
  String get nextRuntimeSyncLabel => _nextDueLabel(
        latestDeviceStateRecord?.recordedAtIso ?? activeDevice?.lastSyncAtIso,
        max(1, settings.latestSyncMinutes),
      );
  String get localQueueStatusLabel =>
      'vitals ${localDatabaseSummary.pendingVitalCount} · GPS ${localDatabaseSummary.pendingLocationCount} · device ${localDatabaseSummary.pendingDeviceStateCount}';
  bool get isSelectedDataStale =>
      _isIsoOlderThan(_freshnessReferenceIso, settings.latestSyncMinutes);
  bool get needsManualSync =>
      activeDevice != null && (!hasRealVitals || isSelectedDataStale);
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

  String get staleDataTitle {
    if (activeDevice == null) {
      return 'Нет подключённого устройства';
    }
    if (!hasRealVitals && !hasRealLocations) {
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
      return 'viewer only';
    }
    return activeDevice == null
        ? 'L1+L2 collector ожидает первое устройство'
        : 'L1 system + L2 BLE collector активны';
  }

  String get cacheStatus =>
      'SharedPreferences: настройки, onboarding, active ids и короткие UI-флаги. SQLite: локальные vitals, GPS и device trail.';

  bool get hasHealthConnectAvailable => _platformRuntime.healthConnectAvailable;

  String get healthConnectStatusLabel =>
      hasHealthConnectAvailable ? 'доступен' : 'не найден';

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

    if (hasHealthConnectAvailable) {
      return xiaomiFlow
          ? 'Health Connect найден. Это правильный системный путь для Android, но bridge чтения из него в нашем приложении ещё не подключён.'
          : 'Health Connect найден в системе. Для Android health-layer это правильный канал на будущее.';
    }

    return xiaomiFlow
        ? 'Health Connect не найден. Для Xiaomi / Redmi / Mi Fitness на Android без него данные будут собираться плохо или не придут вовсе.'
        : 'Health Connect не найден в системе. Для части Android health-сценариев сбор будет ограничен.';
  }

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
              title: 'Pulse ${item.pulse} bpm · SpO2 ${item.spo2}%',
              subtitle: item.sourceAdapterId,
              measuredAtIso: item.measuredAtIso,
              receivedAtIso: item.receivedAtIso,
              qualityLabel:
                  item.batteryPct > 0 ? 'battery ${item.batteryPct}%' : null,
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
      latestDeviceStateRecord?.recordedAtIso ??
      latestLocationRecord?.measuredAtIso ??
      activeDevice?.lastSyncAtIso;

  bool _isIsoOlderThan(String? isoString, int minutes) {
    return TimeHelper.isIsoOlderThanMinutes(isoString, minutes);
  }

  int get _gpsDueMinutes {
    final latest = latestLocationRecord;
    if (latest == null) {
      return max(1, settings.gpsIntervalMinutes);
    }
    if (latest.accuracyM > settings.gpsAccuracyTargetM) {
      return max(1, settings.gpsRetryPoorAccuracyMinutes);
    }
    return max(1, settings.gpsIntervalMinutes);
  }

  String _nextDueLabel(String? isoString, int minutes) {
    return TimeHelper.formatNextDueLabel(isoString, minutes);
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
    return PermissionsLayer.permissionsForWatch(_permissionsLayerContext, watch);
  }

  List<AppPermissionState> get currentFlowPermissions {
    return PermissionsLayer.currentFlowPermissions(_permissionsLayerContext);
  }

  List<AppPermissionState> get blockingPermissions =>
      PermissionsLayer.blockingPermissions(_permissionsLayerContext);

  PermissionsLayerContext get _permissionsLayerContext =>
      PermissionsLayerContext(
        deviceLab: _deviceLab,
        platformBridgeService: _platformBridgeService,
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
        readHealthConnectAvailable: () => _platformRuntime.healthConnectAvailable,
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
        platformBridgeService: _platformBridgeService,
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
      );

  BootLayerContext get _bootLayerContext => BootLayerContext(
        platformBridgeService: _platformBridgeService,
        locationCaptureService: _locationCaptureService,
        gpsPolicyService: _gpsPolicyService,
        notificationsContext: _notificationsLayerContext,
        readSettings: () => _prefsState.settings,
        readHeadlessRuntimeOwnsCollection: () => headlessRuntimeOwnsCollection,
        formatTimestampLabel: AppControllerRuntime(this).formatTimestampLabelImpl,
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
        restartGpsPolicyLoop: _restartGpsPolicyLoop,
        commit: _commit,
      );

  Future<void> addTestDeviceForDebug() =>
      AppControllerDevices(this).addTestDeviceForDebug();

  Future<void> addScannedDevice(DiscoveredDevice device) =>
      AppControllerDevices(this).addScannedDevice(device);

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) =>
      AppControllerDevices(this).pairDiscoveredDevice(device);

  Future<void> refreshActiveDeviceRuntimeState() =>
      AppControllerDevices(this).refreshActiveDeviceRuntimeState();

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

  Future<void> _initializeLocalRuntime() =>
      AppControllerRuntime(this).initializeLocalRuntime();

  Future<void> refreshSystemPermissionState({bool notify = true}) =>
      AppControllerRuntime(this).refreshSystemPermissionStateImpl(
        notify: notify,
      );
  Future<void> handlePermissionAction(String permissionId) =>
      AppControllerRuntime(this).handlePermissionActionImpl(permissionId);
  Future<void> openAppSettings() =>
      AppControllerRuntime(this).openAppSettingsImpl();
  Future<void> openLocationSettings() =>
      AppControllerRuntime(this).openLocationSettingsImpl();
  Future<bool> hasShownPermissionCenter() =>
      StorageLayer.hasShownPermissionCenter();
  Future<void> markPermissionCenterShown() =>
      StorageLayer.markPermissionCenterShown();
  Future<void> sendNotificationPreview(String type) =>
      AppControllerRuntime(this).sendNotificationPreview(type);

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

  List<int> pulseSeriesForSelectedWard({int fallbackLimit = 7}) {
    final wardId = currentWardStorageId;
    final deviceId = activeDevice?.deviceId ?? '';
    final points = _recentVitalRecords
        .where(
          (item) =>
              item.wardId == wardId &&
              (deviceId.isEmpty || item.deviceId == deviceId),
        )
        .map((item) => item.pulse)
        .take(12)
        .toList(growable: false)
        .reversed
        .toList(growable: false);
    if (points.isEmpty) {
      if (!isDemoModeEnabled) {
        return const <int>[];
      }
      return selectedWard.pulseHistory
          .take(fallbackLimit)
          .toList(growable: false);
    }
    return points;
  }

  void _restartGpsPolicyLoop() =>
      AppControllerRuntime(this).restartGpsPolicyLoopImpl();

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
    _gpsPolicyService.stop();
    super.dispose();
  }
}

enum RuntimeTimelineKind { vital, location, device }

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
