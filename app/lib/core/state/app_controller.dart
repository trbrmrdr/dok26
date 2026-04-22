import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import '../models/app_permission.dart';
import '../models/discovered_device.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/ward.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/gps_policy_service.dart';
import '../services/local_cache_service.dart';
import '../services/local_database_backend.dart';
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
    required LocalDatabaseBackend localDatabase,
    required LocationCaptureService locationCaptureService,
    required GpsPolicyService gpsPolicyService,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required UiSummaryState uiSummary,
    required LocalDatabaseSummary localDatabaseSummary,
    required List<DeviceVitalRecord> recentVitalRecords,
    required List<DeviceLocationRecord> recentLocationRecords,
    required List<DeviceStateRecord> recentDeviceStateRecords,
  })  : _localDatabase = localDatabase,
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

  final LocalDatabaseBackend _localDatabase;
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
    final localDatabase = await createLocalDatabaseBackend();
    final prefsState = await AppPrefsStore.loadPrefsState();
    final loadedRuntime = await AppPrefsStore.loadDeviceRuntime();
    final uiSummary = await AppPrefsStore.loadUiSummary();
    final deviceRuntime = loadedRuntime.copyWith(
      permissionGrants: <String, bool>{
        ...deviceLab.defaultPermissionGrants,
        ...loadedRuntime.permissionGrants,
      },
    );
    final localDatabaseSummary = await localDatabase.loadSummary();
    final recentVitalRecords = await localDatabase.loadRecentVitals();
    final recentLocationRecords = await localDatabase.loadRecentLocations();
    final recentDeviceStateRecords =
        await localDatabase.loadRecentDeviceStates();

    final controller = AppController._(
      deviceLab: deviceLab,
      deviceScanService: deviceScanService,
      platformBridgeService: platformBridgeService,
      localDatabase: localDatabase,
      locationCaptureService: locationCaptureService,
      gpsPolicyService: gpsPolicyService,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      uiSummary: uiSummary,
      localDatabaseSummary: localDatabaseSummary,
      recentVitalRecords: recentVitalRecords,
      recentLocationRecords: recentLocationRecords,
      recentDeviceStateRecords: recentDeviceStateRecords,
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
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    final threshold = minutes <= 0 ? 1 : minutes;
    return DateTime.now().toUtc().difference(parsed) >=
        Duration(minutes: threshold);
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
    if (isoString == null || isoString.isEmpty) {
      return 'ожидаем первый запуск';
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return 'неизвестно';
    }
    final dueAt = parsed.add(Duration(minutes: minutes));
    final diff = dueAt.difference(DateTime.now().toUtc());
    if (diff.inSeconds <= 0) {
      return 'доступно сейчас';
    }
    if (diff.inMinutes < 1) {
      return 'меньше минуты';
    }
    if (diff.inHours < 1) {
      return 'через ${diff.inMinutes} мин';
    }
    return 'через ${diff.inHours} ч';
  }

  String _formatRuntimeLabel(String? isoString) {
    if (isoString == null || isoString.isEmpty) {
      return 'ещё не было';
    }
    final parsed = DateTime.tryParse(isoString);
    if (parsed == null) {
      return 'неизвестно';
    }
    final local = parsed.toLocal();
    final diff = DateTime.now().difference(local);
    if (diff.inSeconds < 45) {
      return 'только что';
    }
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes} мин назад';
    }
    if (diff.inHours < 24) {
      return '${diff.inHours} ч назад';
    }
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
  }

  String formatTimestampLabel(String? isoString) =>
      _formatRuntimeLabel(isoString);

  bool isPermissionGranted(String permissionId) {
    return deviceRuntime.permissionGrants[permissionId] ??
        _deviceLab.defaultPermissionGrants[permissionId] ??
        false;
  }

  AppPermissionState permissionStateForId(String permissionId) {
    final definition = _deviceLab.permissionById(permissionId);

    if (isPermissionGranted(permissionId)) {
      if (permissionId == 'android.notifications' &&
          !_platformRuntime.notificationsEnabled) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'выключено',
          statusNote:
              'Разрешение уже выдано, но уведомления отключены в системных настройках приложения.',
          actionLabel: 'Открыть настройки',
          actionIntent: AppPermissionActionIntent.openAppSettings,
        );
      }

      return AppPermissionState(
        definition: definition,
        status: AppPermissionStatus.granted,
        statusLabel: 'дано',
        statusNote: 'Доступ уже выдан и сейчас учитывается в runtime.',
        actionLabel: 'Проверить',
        actionIntent: AppPermissionActionIntent.refresh,
      );
    }

    switch (permissionId) {
      case 'android.bluetooth':
        if (!_platformRuntime.bluetoothEnabled) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.serviceDisabled,
            statusLabel: 'bluetooth off',
            statusNote:
                'Системный Bluetooth сейчас выключен. Сначала включи его, потом повтори запрос.',
            actionLabel: 'Открыть Bluetooth',
            actionIntent: AppPermissionActionIntent.openBluetoothSettings,
          );
        }
        break;
      case 'android.location':
        if (!_locationAccess.serviceEnabled) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.serviceDisabled,
            statusLabel: 'gps off',
            statusNote:
                'Служба геолокации выключена на телефоне. Без неё нельзя собрать GPS и BLE discover будет ограничен.',
            actionLabel: 'Включить геолокацию',
            actionIntent: AppPermissionActionIntent.openLocationSettings,
          );
        }
        if (_locationAccess.deniedForever) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.needsSettings,
            statusLabel: 'только через настройки',
            statusNote:
                'Android больше не даёт этот доступ из системного диалога. Его нужно вернуть вручную в настройках приложения.',
            actionLabel: 'Открыть настройки',
            actionIntent: AppPermissionActionIntent.openAppSettings,
          );
        }
        break;
      case 'android.background_location':
        if (!_locationAccess.serviceEnabled) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.serviceDisabled,
            statusLabel: 'gps off',
            statusNote:
                'Служба геолокации выключена. Сначала включи её, иначе фоновые GPS-точки не пойдут.',
            actionLabel: 'Включить геолокацию',
            actionIntent: AppPermissionActionIntent.openLocationSettings,
          );
        }
        if (!_locationAccess.permissionGranted) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.blocked,
            statusLabel: 'нужна базовая геопозиция',
            statusNote:
                'Сначала нужно выдать обычный доступ к геолокации, и только потом запрашивать фоновую геолокацию.',
            actionLabel: 'Выдать геопозицию',
            actionIntent: AppPermissionActionIntent.request,
          );
        }
        if (_locationAccess.deniedForever) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.needsSettings,
            statusLabel: 'только через настройки',
            statusNote:
                'Фоновая геолокация больше не поднимется из обычного диалога. Её нужно включить в системных настройках.',
            actionLabel: 'Открыть настройки',
            actionIntent: AppPermissionActionIntent.openAppSettings,
          );
        }
        break;
      default:
        break;
    }

    return AppPermissionState(
      definition: definition,
      status: AppPermissionStatus.requestable,
      statusLabel: 'не дано',
      statusNote: definition.missingText,
      actionLabel: 'Запросить',
      actionIntent: AppPermissionActionIntent.request,
    );
  }

  List<AppPermissionState> permissionsForWatch(DebugWatchDevice watch) {
    return watch.requiredPermissionIds
        .map(
          permissionStateForId,
        )
        .toList();
  }

  List<AppPermissionState> get currentFlowPermissions {
    return _requiredPermissionIdsForCurrentFlow()
        .map(permissionStateForId)
        .toList(growable: false);
  }

  List<AppPermissionState> get blockingPermissions =>
      currentFlowPermissions.where((item) => item.isBlocking).toList();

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
      AppPrefsStore.hasShownPermissionCenter();
  Future<void> markPermissionCenterShown() =>
      AppPrefsStore.markPermissionCenterShown();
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
    _prefsState = prefsState.copyWith(controlForm: next);
    _commit('Профиль носителя обновлён.');
  }

  void updateTrustForm(TrustForm next) {
    _prefsState = prefsState.copyWith(trustForm: next);
    _commit('Права доверенного лица обновлены.');
  }

  void updateSettings(AppSettings next) {
    _prefsState = prefsState.copyWith(settings: next);
    _restartGpsPolicyLoop();
    _commit('Настройки приложения сохранены.');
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

  List<String> _requiredPermissionIdsForCurrentFlow() =>
      AppControllerRuntime(this).requiredPermissionIdsForCurrentFlowImpl();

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
