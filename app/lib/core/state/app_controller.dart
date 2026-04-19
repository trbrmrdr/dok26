import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/app_snapshot.dart';
import '../models/discovered_device.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/runtime_store_state.dart';
import '../models/ward.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/local_cache_service.dart';
import '../services/local_database_service.dart';
import '../services/location_capture_service.dart';
import '../services/runtime_store_service.dart';
import '../services/server_service.dart';
import '../sync/connector_adapter.dart';
import '../sync/sync_coordinator.dart';

class AppController extends ChangeNotifier {
  AppController._({
    required DeviceLabService deviceLab,
    required DeviceScanService deviceScanService,
    required LocalCacheService localCache,
    required LocalDatabaseService localDatabaseService,
    required LocationCaptureService locationCaptureService,
    required RuntimeStoreService runtimeStoreService,
    required ServerService serverService,
    required SyncCoordinator syncCoordinator,
    required AppSnapshot snapshot,
    required RuntimeStoreState runtimeStore,
    required ServerRuntimeState serverRuntime,
    required LocalDatabaseSummary localDatabaseSummary,
    required List<DeviceVitalRecord> recentVitalRecords,
    required List<DeviceLocationRecord> recentLocationRecords,
  })  : _localCache = localCache,
        _localDatabaseService = localDatabaseService,
        _locationCaptureService = locationCaptureService,
        _runtimeStoreService = runtimeStoreService,
        _deviceLab = deviceLab,
        _deviceScanService = deviceScanService,
        _serverService = serverService,
        _syncCoordinator = syncCoordinator,
        _snapshot = snapshot,
        _runtimeStore = runtimeStore,
        _serverRuntime = serverRuntime,
        _localDatabaseSummary = localDatabaseSummary,
        _recentVitalRecords = recentVitalRecords,
        _recentLocationRecords = recentLocationRecords;

  final LocalCacheService _localCache;
  final LocalDatabaseService _localDatabaseService;
  final LocationCaptureService _locationCaptureService;
  final RuntimeStoreService _runtimeStoreService;
  final DeviceLabService _deviceLab;
  final DeviceScanService _deviceScanService;
  final ServerService _serverService;
  final SyncCoordinator _syncCoordinator;

  AppSnapshot _snapshot;
  RuntimeStoreState _runtimeStore;
  ServerRuntimeState _serverRuntime;
  LocalDatabaseSummary _localDatabaseSummary;
  List<DeviceVitalRecord> _recentVitalRecords;
  List<DeviceLocationRecord> _recentLocationRecords;
  FlashMessage? _flash;
  Timer? _flashTimer;
  bool _isSyncingWard = false;
  double _wardSyncProgress = 0;
  String _wardSyncStatus = 'Ожидание синхронизации.';

  static Future<AppController> bootstrap() async {
    const deviceLab = DeviceLabService();
    const deviceScanService = DeviceScanService();
    const locationCaptureService = LocationCaptureService();
    final localCache = await LocalCacheService.create();
    final localDatabaseService = await LocalDatabaseService.create();
    final runtimeStoreService = await RuntimeStoreService.create();
    final serverService = ServerService();
    final syncCoordinator = SyncCoordinator(serverService: serverService);
    final cachedSnapshot = localCache.loadSnapshot();
    final runtimeStore = runtimeStoreService.loadState();
    final seed = AppSnapshot.seed();
    final snapshot = cachedSnapshot == null
        ? seed
        : cachedSnapshot.copyWith(
            deviceRuntime: cachedSnapshot.deviceRuntime.copyWith(
              permissionGrants: <String, bool>{
                ...deviceLab.defaultPermissionGrants,
                ...cachedSnapshot.deviceRuntime.permissionGrants,
              },
            ),
          );
    final runtime = await serverService.boot();
    final localDatabaseSummary = await localDatabaseService.loadSummary();
    final recentVitalRecords = await localDatabaseService.loadRecentVitals();
    final recentLocationRecords =
        await localDatabaseService.loadRecentLocations();

    final controller = AppController._(
      deviceLab: deviceLab,
      deviceScanService: deviceScanService,
      localCache: localCache,
      localDatabaseService: localDatabaseService,
      locationCaptureService: locationCaptureService,
      runtimeStoreService: runtimeStoreService,
      serverService: serverService,
      syncCoordinator: syncCoordinator,
      snapshot: snapshot,
      runtimeStore: runtimeStore,
      serverRuntime: runtime,
      localDatabaseSummary: localDatabaseSummary,
      recentVitalRecords: recentVitalRecords,
      recentLocationRecords: recentLocationRecords,
    );

    controller._runtimeStore = await runtimeStoreService.recordBoot();
    await controller._persist();
    return controller;
  }

  AppSnapshot get snapshot => _snapshot;
  AppPrefsState get prefsState => _snapshot.prefsState;
  DeviceRuntimeState get deviceRuntime => _snapshot.deviceRuntime;
  UiSummaryState get uiSummary => _snapshot.uiSummary;
  RuntimeStoreState get runtimeStore => _runtimeStore;
  FlashMessage? get flash => _flash;
  ServerRuntimeState get serverRuntime => _serverRuntime;
  LocalDatabaseSummary get localDatabaseSummary => _localDatabaseSummary;
  List<DeviceVitalRecord> get recentVitalRecords => _recentVitalRecords;
  List<DeviceLocationRecord> get recentLocationRecords =>
      _recentLocationRecords;
  DeviceVitalRecord? get latestVitalRecord =>
      _recentVitalRecords.isEmpty ? null : _recentVitalRecords.first;
  DeviceLocationRecord? get latestLocationRecord =>
      _recentLocationRecords.isEmpty ? null : _recentLocationRecords.first;
  List<ConnectorAdapter> get adapters => _syncCoordinator.adapters;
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

  Ward get selectedWard => _snapshot.selectedWard;
  List<DeviceBinding> get connectedDevices => deviceRuntime.connectedDevices;
  bool get hasConnectedDevices => connectedDevices.isNotEmpty;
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

  bool hasRuntimeDataFor(DeviceBinding? device) {
    if (device == null) {
      return false;
    }

    return device.isTestDevice ||
        ((device.lastSyncAtIso?.trim().isNotEmpty ?? false));
  }

  DebugWatchDevice? get knownWatchProfile {
    final model = activeDevice?.watchModel ?? prefsState.controlForm.watchModel;
    return _deviceLab.watchByModel(model);
  }

  bool get isSyncingWard => _isSyncingWard;
  double get wardSyncProgress => _wardSyncProgress;
  String get wardSyncStatus => _wardSyncStatus;
  bool get canAddTestDevice => kDebugMode;
  bool get hasPersistedVitals => _localDatabaseSummary.vitalCount > 0;
  bool get hasPersistedLocations => _localDatabaseSummary.locationCount > 0;

  String get cacheStatus =>
      'SharedPreferences: UI snapshot + runtime trail. SQLite: локальные vitals/location сохраняются отдельно.';

  bool isPermissionGranted(String permissionId) {
    return deviceRuntime.permissionGrants[permissionId] ??
        _deviceLab.defaultPermissionGrants[permissionId] ??
        false;
  }

  List<DevicePermissionState> permissionsForWatch(DebugWatchDevice watch) {
    return watch.requiredPermissionIds
        .map(
          (permissionId) => DevicePermissionState(
            definition: _deviceLab.permissionById(permissionId),
            granted: isPermissionGranted(permissionId),
          ),
        )
        .toList();
  }

  List<DevicePermissionState> get currentFlowPermissions {
    final known = knownWatchProfile;
    if (known != null) {
      return permissionsForWatch(known);
    }

    return _requiredPermissionIdsForCurrentFlow()
        .map(
          (permissionId) => DevicePermissionState(
            definition: _deviceLab.permissionById(permissionId),
            granted: isPermissionGranted(permissionId),
          ),
        )
        .toList(growable: false);
  }

  List<DevicePermissionState> get blockingPermissions => currentFlowPermissions
      .where((item) => item.definition.required && !item.granted)
      .toList();

  String get currentFreshnessTarget =>
      knownWatchProfile?.freshnessTarget ?? _fallbackFreshnessTarget();

  List<String> get currentSyncNowSteps =>
      knownWatchProfile?.syncNowSteps ?? _fallbackSyncSteps();

  List<String> get currentTroubleshooting =>
      knownWatchProfile?.troubleshooting ?? _fallbackTroubleshooting();

  List<String> get currentFreshnessChecks =>
      knownWatchProfile?.freshnessChecks ?? _fallbackFreshnessChecks();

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

  void updateControlForm(ControlForm next) {
    _snapshot = _snapshot.copyWith(
      prefsState: prefsState.copyWith(controlForm: next),
    );
    _commit('Профиль носителя обновлён.');
  }

  void updateTrustForm(TrustForm next) {
    _snapshot = _snapshot.copyWith(
      prefsState: prefsState.copyWith(trustForm: next),
    );
    _commit('Права доверенного лица обновлены.');
  }

  void updateSettings(AppSettings next) {
    _snapshot = _snapshot.copyWith(
      prefsState: prefsState.copyWith(settings: next),
    );
    _commit('Настройки приложения сохранены.');
  }

  void selectWard(String wardId) {
    _snapshot = _snapshot.copyWith(
      uiSummary: uiSummary.copyWith(selectedWardId: wardId),
    );
    notifyListeners();
    unawaited(_refreshLocalDatabaseState());
    unawaited(_persist());
  }

  void selectAdapter(String adapterId) {
    _snapshot = _snapshot.copyWith(
      deviceRuntime: deviceRuntime.copyWith(selectedAdapterId: adapterId),
    );
    _commit('Слой подключения переключён.');
  }

  void activateDevice(String deviceId) {
    DeviceBinding? nextBinding;
    for (final device in connectedDevices) {
      if (device.deviceId == deviceId) {
        nextBinding = device;
        break;
      }
    }
    if (nextBinding == null) {
      return;
    }

    _snapshot = _snapshot.copyWith(
      deviceRuntime: deviceRuntime.copyWith(
        activeDeviceId: nextBinding.deviceId,
        deviceBinding: nextBinding,
        selectedAdapterId: nextBinding.adapterId,
      ),
      prefsState: prefsState.copyWith(
        controlForm: prefsState.controlForm.copyWith(
          watchModel: nextBinding.watchModel,
          sourceType: nextBinding.adapterId,
        ),
      ),
    );
    unawaited(_refreshLocalDatabaseState());
    _commit('Активное устройство переключено на ${nextBinding.watchModel}.');
  }

  void togglePermissionGrant(String permissionId) {
    final next = <String, bool>{
      ..._deviceLab.defaultPermissionGrants,
      ...deviceRuntime.permissionGrants,
    };
    next[permissionId] = !(next[permissionId] ?? false);
    _snapshot = _snapshot.copyWith(
      deviceRuntime: deviceRuntime.copyWith(permissionGrants: next),
    );
    _commit('Permission state обновлён.');
  }

  Future<void> addTestDeviceForDebug() async {
    if (!kDebugMode) {
      return;
    }

    final watch = _deviceLab.debugTestWatchForPlatform(currentPlatform);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final binding = DeviceBinding(
      deviceId: 'test-${DateTime.now().millisecondsSinceEpoch}',
      adapterId: watch.recommendedAdapterId,
      adapterLabel:
          _syncCoordinator.adapterById(watch.recommendedAdapterId).label,
      layerLabel: _syncCoordinator
                  .adapterById(watch.recommendedAdapterId)
                  .layer ==
              ConnectorLayer.healthLayer
          ? 'L1 · Health layer'
          : _syncCoordinator.adapterById(watch.recommendedAdapterId).layer ==
                  ConnectorLayer.vendorSdk
              ? 'L2 · Vendor SDK'
              : 'L3 · Internal companion',
      watchModel: watch.title,
      firmwareVersion: watch.firmware,
      isConnected: true,
      batteryPct: 95,
      statusText: 'Тестовое устройство добавлено вручную для debug-сборки.',
      platform: currentPlatform == DebugPlatform.ios ? 'ios' : 'android',
      companionApp: watch.companionApp,
      bluetoothName: watch.bluetoothName,
      addedAtIso: nowIso,
      lastSyncAtIso: null,
      isTestDevice: true,
    );
    _applyConnectedDevice(binding);
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'debug_device_added',
      message: 'Добавлено тестовое устройство ${binding.watchModel}.',
    );
    _commit('Тестовое устройство добавлено в runtime только для debug.');
  }

  Future<void> addScannedDevice(DiscoveredDevice device) async {
    final known = _deviceLab.watchByModel(device.name);
    final adapterId = known?.recommendedAdapterId ?? 'vendor_sdk';
    final adapter = _syncCoordinator.adapterById(adapterId);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final existing =
        connectedDevices.where((item) => item.deviceId == device.deviceId);
    final previous = existing.isEmpty ? null : existing.first;

    final binding = DeviceBinding(
      deviceId: device.deviceId,
      adapterId: adapterId,
      adapterLabel: adapter.label,
      layerLabel: switch (adapter.layer) {
        ConnectorLayer.healthLayer => 'L1 · Health layer',
        ConnectorLayer.vendorSdk => 'L2 · Vendor SDK',
        ConnectorLayer.internalCompanion => 'L3 · Internal companion',
      },
      watchModel:
          device.name.trim().isEmpty ? device.address : device.name.trim(),
      firmwareVersion: known?.firmware ?? previous?.firmwareVersion ?? '',
      isConnected: device.isConnected || previous?.isConnected == true,
      batteryPct: previous?.batteryPct ?? 0,
      statusText:
          _statusTextForDiscoveredDevice(device, currentBinding: previous),
      platform: device.platform,
      companionApp: known?.companionApp ?? previous?.companionApp ?? '',
      bluetoothName: device.name,
      addedAtIso: previous?.addedAtIso ?? nowIso,
      lastSyncAtIso: previous?.lastSyncAtIso,
      isTestDevice: false,
      lastBleSessionAtIso: previous?.lastBleSessionAtIso,
      gattServices: previous?.gattServices ?? const <DeviceGattService>[],
    );

    _applyConnectedDevice(binding);
    _runtimeStore =
        await _runtimeStoreService.registerBinding(binding: binding);
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'scanned_device_added',
      message:
          'В runtime добавлено реальное устройство ${binding.watchModel} (${device.address}).',
    );
    _commit('Реальное устройство ${binding.watchModel} добавлено.');
  }

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) async {
    final result = await _deviceScanService.pairBleDevice(device.address);
    final eventMessage = switch (result.status) {
      DevicePairStatus.paired =>
        'Pairing завершён для ${device.displayName} (${device.address}).',
      DevicePairStatus.alreadyBonded =>
        'Устройство ${device.displayName} уже было спарено с телефоном.',
      DevicePairStatus.failed =>
        'Pairing завершился неудачно для ${device.displayName}.',
      DevicePairStatus.timeout =>
        'Pairing для ${device.displayName} не завершился за отведённое время.',
      DevicePairStatus.permissionsRequired =>
        'Android не дал BLE-разрешения для pairing ${device.displayName}.',
      DevicePairStatus.bluetoothDisabled =>
        'Pairing остановлен: Bluetooth выключен.',
      DevicePairStatus.unsupported => result.message,
      DevicePairStatus.error => result.message,
    };

    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'device_pair',
      message: eventMessage,
    );

    final pairedDevice = result.device ?? device;
    if (result.isSuccess) {
      await addScannedDevice(pairedDevice);
      return result;
    }

    setFlash(
      FlashMessage(
        tone: result.status == DevicePairStatus.error ||
                result.status == DevicePairStatus.failed ||
                result.status == DevicePairStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
    notifyListeners();
    return result;
  }

  Future<void> refreshActiveDeviceRuntimeState() async {
    final current = activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final probe = await _deviceScanService.probeBleDevice(current.deviceId);
    if (probe == null) {
      _commit(
        'Не удалось получить состояние Bluetooth для ${current.watchModel}.',
        tone: FlashTone.danger,
      );
      return;
    }

    final nextBinding = current.copyWith(
      isConnected: probe.isConnected,
      bluetoothName:
          probe.name.trim().isEmpty ? current.bluetoothName : probe.name.trim(),
      statusText:
          _statusTextForDiscoveredDevice(probe, currentBinding: current),
    );

    _applyConnectedDevice(nextBinding);
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'device_runtime_probe',
      message:
          'Проверено состояние ${nextBinding.watchModel}: ${nextBinding.statusText}',
    );
    _commit('Статус устройства ${nextBinding.watchModel} обновлён.');
  }

  Future<void> pairActiveDevice() async {
    final current = activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final result = await _deviceScanService.pairBleDevice(current.deviceId);
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'device_pair_active',
      message: result.message,
    );

    final pairedDevice = result.device;
    if (pairedDevice != null) {
      final nextBinding = current.copyWith(
        isConnected: pairedDevice.isConnected,
        bluetoothName: pairedDevice.name.trim().isEmpty
            ? current.bluetoothName
            : pairedDevice.name.trim(),
        statusText: _statusTextForDiscoveredDevice(pairedDevice,
            currentBinding: current),
      );
      _applyConnectedDevice(nextBinding);
    }

    if (result.isSuccess) {
      _commit(result.message);
      return;
    }

    setFlash(
      FlashMessage(
        tone: result.status == DevicePairStatus.error ||
                result.status == DevicePairStatus.failed ||
                result.status == DevicePairStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
    notifyListeners();
  }

  Future<void> openActiveBleSession() async {
    final current = activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final result = await _deviceScanService.openBleSession(current.deviceId);
    final eventMessage = result.isSuccess
        ? 'BLE-сессия для ${current.watchModel}: ${result.serviceCount} services, ${result.characteristicCount} characteristics.'
        : result.message;

    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'device_ble_session',
      message: eventMessage,
    );

    if (result.isSuccess) {
      final probedDevice = result.device;
      final nextBinding = current.copyWith(
        isConnected: probedDevice?.isConnected ?? current.isConnected,
        bluetoothName: (probedDevice?.name.trim().isNotEmpty ?? false)
            ? probedDevice!.name.trim()
            : current.bluetoothName,
        statusText: _statusTextForSession(current.watchModel, result),
        lastBleSessionAtIso: DateTime.now().toUtc().toIso8601String(),
        gattServices: result.services
            .map(_mapGattServiceInfoToBinding)
            .toList(growable: false),
      );
      _applyConnectedDevice(nextBinding);
      _commit(
        'BLE-сессия завершена: найдено ${result.serviceCount} services и ${result.characteristicCount} characteristics.',
      );
      return;
    }

    setFlash(
      FlashMessage(
        tone: result.status == DeviceSessionStatus.error ||
                result.status == DeviceSessionStatus.failed ||
                result.status == DeviceSessionStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
    notifyListeners();
  }

  Future<void> connectSelectedAdapter() async {
    final watchModel = prefsState.controlForm.watchModel.trim();
    if (watchModel.isEmpty) {
      _commit(
        'Сначала укажите модель часов или добавьте устройство через окно подключения.',
        tone: FlashTone.danger,
      );
      return;
    }

    final adapter = _syncCoordinator.adapterById(
      deviceRuntime.selectedAdapterId,
    );
    if (!adapter.productionReady) {
      _commit(
        'Реальный коннектор для "${adapter.label}" ещё не подключён. Пока можно только запустить scan и ждать native-интеграцию. Тестовое устройство доступно только из debug-окна добавления.',
        tone: FlashTone.danger,
      );
      return;
    }

    final missing = blockingPermissions;
    if (missing.isNotEmpty) {
      final labels = missing.map((item) => item.definition.title).join(', ');
      _commit(
        'Нет обязательных разрешений: $labels. Пока не дадите доступ, добавить устройство нельзя.',
        tone: FlashTone.danger,
      );
      return;
    }
    try {
      final binding = await _syncCoordinator.connect(
        adapterId: deviceRuntime.selectedAdapterId,
        controlForm: prefsState.controlForm,
      );
      final normalizedBinding = _normalizeConnectedBinding(binding);
      _applyConnectedDevice(normalizedBinding);
      _runtimeStore = await _runtimeStoreService.registerBinding(
        binding: normalizedBinding,
      );
      _commit('Устройство подключено через ${normalizedBinding.adapterLabel}.');
    } on StateError catch (error) {
      _commit(
        error.message,
        tone: FlashTone.danger,
      );
    }
  }

  Future<DeviceScanResult> startDeviceScan() async {
    final result = await _deviceScanService.scanNearbyDevices();
    final eventMessage = switch (result.status) {
      DeviceScanStatus.ok => result.devices.isEmpty
          ? 'Сканирование завершено: реальные устройства рядом не найдены.'
          : 'Сканирование завершено: найдено ${result.devices.length} реальных устройств.',
      DeviceScanStatus.permissionsRequired =>
        'Сканирование остановлено: не даны системные BLE-разрешения.',
      DeviceScanStatus.bluetoothDisabled =>
        'Сканирование остановлено: Bluetooth выключен на телефоне.',
      DeviceScanStatus.unsupported => result.message,
      DeviceScanStatus.error => result.message,
    };

    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'device_scan',
      message: eventMessage,
    );

    setFlash(
      FlashMessage(
        tone: result.status == DeviceScanStatus.ok
            ? FlashTone.success
            : FlashTone.info,
        text: result.message,
      ),
    );
    notifyListeners();
    return result;
  }

  Future<void> openBluetoothSettings() async {
    final opened = await _deviceScanService.openBluetoothSettings();
    if (!opened) {
      _commit(
        'Не удалось открыть системные настройки Bluetooth.',
        tone: FlashTone.danger,
      );
      return;
    }

    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'bluetooth_settings_opened',
      message: 'Открыты системные настройки Bluetooth.',
    );
    notifyListeners();
  }

  List<int> pulseSeriesForSelectedWard({int fallbackLimit = 7}) {
    final wardId = selectedWard.id;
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
      return selectedWard.pulseHistory
          .take(fallbackLimit)
          .toList(growable: false);
    }
    return points;
  }

  Future<void> captureCurrentLocation() async {
    final active = activeDevice;
    final result = await _locationCaptureService.captureCurrentPosition(
      prefsState.settings,
    );

    _syncLocationPermissionGrants(
      granted: result.permissionGranted,
      backgroundGranted: result.backgroundGranted,
    );

    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'gps_capture',
      message: result.message,
    );

    if (!result.isSuccess || result.point == null) {
      setFlash(
        FlashMessage(
          tone: result.status == LocationCaptureStatus.error ||
                  result.status == LocationCaptureStatus.permissionDeniedForever
              ? FlashTone.danger
              : FlashTone.info,
          text: result.message,
        ),
      );
      notifyListeners();
      return;
    }

    final point = result.point!;
    final record = DeviceLocationRecord(
      id: 'loc-${DateTime.now().microsecondsSinceEpoch}',
      wardId: selectedWard.id,
      deviceId: active?.deviceId ?? 'phone-only',
      sourceAdapterId: active?.adapterId ?? 'gps_only',
      measuredAtIso: point.measuredAtIso,
      receivedAtIso: DateTime.now().toUtc().toIso8601String(),
      latitude: point.latitude,
      longitude: point.longitude,
      accuracyM: point.accuracyM,
      provider: point.provider,
      uploadState: 'queued',
    );
    await _localDatabaseService.insertLocation(record);
    await _refreshLocalDatabaseState();

    _replaceWard(
      selectedWard.copyWith(
        locationLabel: point.coordinateLabel,
        locationAge: 'только что',
        note: result.message,
      ),
    );
    _commit(result.message);
  }

  Future<void> refreshSelectedWard() async {
    if (_isSyncingWard) {
      return;
    }

    final currentBinding = activeDevice;
    if (currentBinding == null) {
      _commit(
        'Сначала добавьте и активируйте устройство.',
        tone: FlashTone.danger,
      );
      return;
    }

    final adapter = _syncCoordinator.adapterById(currentBinding.adapterId);
    if (!currentBinding.isTestDevice && !adapter.productionReady) {
      _commit(
        'Для "${currentBinding.watchModel}" реальный sync-коннектор ещё не подключён. Пока доступны только подсказки и runtime-подготовка.',
        tone: FlashTone.danger,
      );
      return;
    }

    _setWardSyncState(
      syncing: true,
      progress: 0.08,
      status: 'Проверяем канал и состояние часов...',
    );
    await Future<void>.delayed(const Duration(milliseconds: 140));
    _setWardSyncState(
      syncing: true,
      progress: 0.32,
      status: 'Считываем последние витальные показатели...',
    );

    final resultFuture = _syncCoordinator.syncWard(
      adapterId: currentBinding.adapterId,
      ward: selectedWard,
      currentBinding: currentBinding,
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _setWardSyncState(
      syncing: true,
      progress: 0.68,
      status: 'Передаём snapshot в локальный state и на server...',
    );
    final result = await resultFuture;
    final nextBinding = currentBinding.copyWith(
      batteryPct: result.ward.batteryPct,
      lastSyncAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    _applyConnectedDevice(nextBinding, shouldNotify: false);
    _runtimeStore = await _runtimeStoreService.queueWardSnapshot(
      ward: result.ward,
      binding: nextBinding,
    );
    final vitalRecord = DeviceVitalRecord(
      id: 'vital-${DateTime.now().microsecondsSinceEpoch}',
      wardId: result.ward.id,
      deviceId: nextBinding.deviceId,
      sourceAdapterId: nextBinding.adapterId,
      measuredAtIso: DateTime.now().toUtc().toIso8601String(),
      receivedAtIso: DateTime.now().toUtc().toIso8601String(),
      pulse: result.ward.lastPulse,
      spo2: result.ward.spo2,
      batteryPct: result.ward.batteryPct,
      uploadState: 'queued',
    );
    await _localDatabaseService.insertVital(vitalRecord);
    await _refreshLocalDatabaseState();
    _replaceWard(result.ward);
    _serverRuntime = ServerRuntimeState(
      ready: true,
      statusLine: result.serverStatus.statusLine,
      lastBootLabel: _serverRuntime.lastBootLabel,
    );
    _runtimeStore = await _runtimeStoreService.markUploadAck(
      message: 'Server подтвердил приём snapshot для ${result.ward.name}.',
    );
    _setWardSyncState(
      syncing: true,
      progress: 1,
      status: 'Последнее обновление: ${result.ward.syncAge}.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));
    _setWardSyncState(
      syncing: false,
      progress: 1,
      status: 'Последнее обновление: ${result.ward.syncAge}.',
    );
    _commit('Синхронизация завершена.');
  }

  Future<void> triggerSos() async {
    final ward = selectedWard;
    final alert = WardAlert(
      id: 'alert-sos-${DateTime.now().millisecondsSinceEpoch}',
      title: 'SOS сигнал отправлен',
      message:
          'Сформирован тревожный пакет: ${ward.lastPulse} bpm, battery ${ward.batteryPct}%, ${ward.locationLabel}.',
      severity: AlertSeverity.critical,
      status: AlertState.newAlert,
      triggeredAt: 'сейчас',
    );

    final updatedWard = ward.copyWith(
      online: true,
      syncAge: 'только что',
      locationAge: 'только что',
      alerts: <WardAlert>[alert, ...ward.alerts],
    );
    _replaceWard(updatedWard);
    final result = await _syncCoordinator.sendSos(
      ward: updatedWard,
      currentBinding: deviceRuntime.deviceBinding,
    );
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'sos_sent',
      message: 'Тревожный пакет отправлен для ${updatedWard.name}.',
    );
    _serverRuntime = ServerRuntimeState(
      ready: true,
      statusLine: result.statusLine,
      lastBootLabel: _serverRuntime.lastBootLabel,
    );
    _commit('SOS отправлен доверенным лицам и на сервер.',
        tone: FlashTone.danger);
  }

  void acknowledgeAlert([String? alertId]) {
    final ward = selectedWard;
    final alerts = <WardAlert>[];
    for (var i = 0; i < ward.alerts.length; i += 1) {
      final current = ward.alerts[i];
      if ((alertId != null && current.id == alertId) ||
          (alertId == null && i == 0)) {
        alerts.add(current.copyWith(status: AlertState.acked));
      } else {
        alerts.add(current);
      }
    }
    _replaceWard(ward.copyWith(alerts: alerts));
    _commit('Тревога подтверждена.');
  }

  void addDemoWard() {
    final nextId = 'ward-${DateTime.now().millisecondsSinceEpoch}';
    final nextWard = Ward(
      id: nextId,
      name: 'Соколова Анна Сергеевна',
      age: 11,
      relation: 'дочь',
      locationLabel: 'Школа № 57',
      locationAge: '4 мин назад',
      online: true,
      lastPulse: 88,
      spo2: 98,
      batteryPct: 71,
      syncAge: '34 сек назад',
      note: 'Новая тестовая связь добавлена в список.',
      diagnosis: 'Без специальных показаний',
      medicines: 'Нет постоянного приёма',
      allergies: 'Орехи',
      doctor: 'Педиатр Орлова',
      doctorPhone: '+7 999 222-11-44',
      emergencyNote: 'При тревоге сначала уведомить родителя.',
      permissions:
          const WardPermissions(vitals: true, location: true, alerts: true),
      pulseHistory: const <int>[86, 88, 87, 89, 88, 87, 88],
      alerts: const <WardAlert>[],
    );
    _snapshot = _snapshot.copyWith(
      uiSummary: uiSummary.copyWith(
        wards: <Ward>[nextWard, ...uiSummary.wards],
        selectedWardId: nextId,
      ),
    );
    _commit('Тестовый профиль добавлен.');
  }

  void toggleWardPermission(String permissionKey) {
    final ward = selectedWard;
    final permissions = ward.permissions;
    final nextPermissions = switch (permissionKey) {
      'vitals' => permissions.copyWith(vitals: !permissions.vitals),
      'location' => permissions.copyWith(location: !permissions.location),
      'alerts' => permissions.copyWith(alerts: !permissions.alerts),
      _ => permissions,
    };
    _replaceWard(ward.copyWith(permissions: nextPermissions));
    _commit('Права доступа обновлены.');
  }

  Future<void> simulateServerRestore() async {
    _serverRuntime = await _serverService.boot();
    _runtimeStore = await _runtimeStoreService.logEvent(
      code: 'server_restore',
      message: 'Служебный server listener перезапущен вручную.',
    );
    notifyListeners();
  }

  Future<void> clearRuntimeQueueTrail() async {
    _runtimeStore = await _runtimeStoreService.clearDebugTrail();
    setFlash(
      const FlashMessage(
        tone: FlashTone.success,
        text: 'Локальная runtime-очередь и runtime trail очищены.',
      ),
    );
    notifyListeners();
  }

  void nudgeSelectedWard() {
    final ward = selectedWard;
    final random = Random();
    final nextPulse = max(60, ward.lastPulse + (random.nextBool() ? 2 : -2));
    _replaceWard(
      ward.copyWith(
        lastPulse: nextPulse,
        syncAge: 'сейчас',
        locationAge: '1 мин назад',
        batteryPct: max(12, ward.batteryPct - 1),
        pulseHistory: <int>[...ward.pulseHistory.skip(1), nextPulse],
      ),
    );
    _commit('Локальный preview обновлён.');
  }

  List<String> _requiredPermissionIdsForCurrentFlow() {
    final platform = currentPlatform;
    final adapterId = deviceRuntime.selectedAdapterId;
    if (platform == DebugPlatform.ios) {
      return switch (adapterId) {
        'health_layer' => <String>[
            'ios.notifications',
            'ios.healthkit',
            'ios.background_refresh',
          ],
        'vendor_sdk' => <String>[
            'ios.notifications',
            'ios.bluetooth',
            'ios.background_refresh',
          ],
        _ => <String>[
            'ios.notifications',
            'ios.bluetooth',
          ],
      };
    }

    return switch (adapterId) {
      'health_layer' => <String>[
          'android.notifications',
          'android.health_connect',
        ],
      'vendor_sdk' => <String>[
          'android.notifications',
          'android.bluetooth',
          'android.location',
        ],
      _ => <String>[
          'android.notifications',
          'android.bluetooth',
          'android.location',
        ],
    };
  }

  String _fallbackFreshnessTarget() {
    return switch (deviceRuntime.selectedAdapterId) {
      'health_layer' =>
        'Нормальная свежесть: системный health-слой обновляет summary пакетно. Если данные старые, открой companion app и затем запроси sync.',
      'vendor_sdk' =>
        'Нормальная свежесть: vendor/BLE слой должен подтягивать новые данные после foreground-сессии и ручного refresh.',
      _ =>
        'Research-слой не считается основным. Для боевого режима ориентируйся на Health Layer или Vendor SDK.',
    };
  }

  List<String> _fallbackSyncSteps() {
    final companion = activeDevice?.companionApp;
    final companionLine = companion == null || companion.isEmpty
        ? 'Открыть companion app устройства и проверить, что часы действительно подключены.'
        : 'Открыть $companion и дождаться, пока часы будут показаны как connected.';
    return <String>[
      'Проверить Bluetooth, системные разрешения и то, что телефон видит часы рядом.',
      companionLine,
      'Если нужен новый пульс или свежий пакет, открыть соответствующий экран на часах и выполнить ручное измерение.',
      'Вернуться в приложение и нажать "Запросить sync сейчас".',
    ];
  }

  List<String> _fallbackTroubleshooting() {
    return <String>[
      'Если данных нет, сначала открой companion app вручную и не полагайся только на фон.',
      'Проверь обязательные разрешения для текущего адаптера.',
      'Если часы давно не обновлялись, переподключи устройство и заново запусти первую синхронизацию.',
    ];
  }

  List<String> _fallbackFreshnessChecks() {
    return <String>[
      'Меняется время последней синхронизации.',
      'Меняются battery, pulse, шаги или другие summary-поля.',
      'В runtime store появляется новый queue/ack trail.',
    ];
  }

  String _statusTextForDiscoveredDevice(
    DiscoveredDevice device, {
    DeviceBinding? currentBinding,
  }) {
    final hasInventory = currentBinding?.hasGattInventory ?? false;
    if (device.isConnected) {
      return hasInventory
          ? 'Часы подключены к телефону по Bluetooth. GATT inventory уже снят, можно переходить к живому bridge/sync.'
          : 'Часы подключены к телефону по Bluetooth. Ждём рабочий pairing-bridge и первый живой sync.';
    }
    if (device.isBonded) {
      return hasInventory
          ? 'Часы уже спарены с телефоном. Последний GATT inventory сохранён, но активного соединения сейчас нет.'
          : 'Часы уже спарены с телефоном, но сейчас нет активного соединения.';
    }
    return hasInventory
        ? 'Устройство ранее прошло BLE-сессию, но сейчас не в активном соединении. Для нового inventory или sync повтори подключение.'
        : 'Обнаружено реальным BLE-сканом. Ждёт pairing и первого живого sync.';
  }

  String _statusTextForSession(
    String watchModel,
    DeviceSessionResult result,
  ) {
    if (!result.isSuccess) {
      return result.message;
    }

    final profile = _deviceLab.watchByModel(watchModel);
    final companionHint = profile?.companionApp.trim().isNotEmpty == true
        ? ' Дальше можно сопоставлять GATT со схемой ${profile!.companionApp}.'
        : '';
    return 'BLE-сессия завершена. Снят GATT inventory: ${result.serviceCount} services, ${result.characteristicCount} characteristics.$companionHint';
  }

  Future<void> _refreshLocalDatabaseState() async {
    final wardId = selectedWard.id;
    final deviceId = activeDevice?.deviceId;
    _localDatabaseSummary = await _localDatabaseService.loadSummary(
      wardId: wardId,
      deviceId: deviceId,
    );
    _recentVitalRecords = await _localDatabaseService.loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
    _recentLocationRecords = await _localDatabaseService.loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
  }

  void _syncLocationPermissionGrants({
    required bool granted,
    required bool backgroundGranted,
  }) {
    final next = <String, bool>{
      ..._deviceLab.defaultPermissionGrants,
      ...deviceRuntime.permissionGrants,
    };
    next['android.location'] = granted;
    next['android.background_location'] = backgroundGranted;
    _snapshot = _snapshot.copyWith(
      deviceRuntime: deviceRuntime.copyWith(permissionGrants: next),
    );
  }

  DeviceBinding _normalizeConnectedBinding(
    DeviceBinding binding, {
    bool isTestDevice = false,
  }) {
    final known = _deviceLab.watchByModel(binding.watchModel);
    final current = activeDevice;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final deviceId = current?.deviceId.isNotEmpty == true
        ? current!.deviceId
        : 'dev-${DateTime.now().millisecondsSinceEpoch}';

    return binding.copyWith(
      deviceId: binding.deviceId.isNotEmpty ? binding.deviceId : deviceId,
      watchModel: binding.watchModel.isNotEmpty
          ? binding.watchModel
          : prefsState.controlForm.watchModel,
      platform: binding.platform.isNotEmpty
          ? binding.platform
          : currentPlatform == DebugPlatform.ios
              ? 'ios'
              : 'android',
      companionApp: binding.companionApp.isNotEmpty
          ? binding.companionApp
          : known?.companionApp ?? '',
      bluetoothName: binding.bluetoothName.isNotEmpty
          ? binding.bluetoothName
          : known?.bluetoothName ?? '',
      firmwareVersion: binding.firmwareVersion.isNotEmpty
          ? binding.firmwareVersion
          : known?.firmware ?? '',
      addedAtIso: binding.addedAtIso.isNotEmpty
          ? binding.addedAtIso
          : current?.addedAtIso ?? nowIso,
      lastSyncAtIso: binding.lastSyncAtIso ?? current?.lastSyncAtIso,
      lastBleSessionAtIso:
          binding.lastBleSessionAtIso ?? current?.lastBleSessionAtIso,
      gattServices: binding.gattServices.isNotEmpty
          ? binding.gattServices
          : current?.gattServices ?? const <DeviceGattService>[],
      isTestDevice: isTestDevice || binding.isTestDevice,
    );
  }

  DeviceGattService _mapGattServiceInfoToBinding(BleGattServiceInfo service) {
    return DeviceGattService(
      uuid: service.uuid,
      isPrimary: service.isPrimary,
      characteristics: service.characteristics
          .map(
            (characteristic) => DeviceGattCharacteristic(
              uuid: characteristic.uuid,
              propertiesLabel: characteristic.propertiesLabel,
            ),
          )
          .toList(growable: false),
    );
  }

  void _applyConnectedDevice(
    DeviceBinding binding, {
    bool shouldNotify = true,
  }) {
    final updatedDevices = <DeviceBinding>[];
    var replaced = false;
    for (final device in connectedDevices) {
      if (device.deviceId == binding.deviceId) {
        updatedDevices.add(binding);
        replaced = true;
      } else {
        updatedDevices.add(device);
      }
    }
    if (!replaced) {
      updatedDevices.insert(0, binding);
    }

    _snapshot = _snapshot.copyWith(
      deviceRuntime: deviceRuntime.copyWith(
        connectedDevices: updatedDevices,
        activeDeviceId: binding.deviceId,
        deviceBinding: binding,
        selectedAdapterId: binding.adapterId,
      ),
      prefsState: prefsState.copyWith(
        controlForm: prefsState.controlForm.copyWith(
          watchModel: binding.watchModel,
          sourceType: binding.adapterId,
        ),
      ),
    );
    if (shouldNotify) {
      notifyListeners();
    }
    unawaited(_refreshLocalDatabaseState());
    unawaited(_persist());
  }

  void _replaceWard(Ward nextWard) {
    final wards = uiSummary.wards
        .map((item) => item.id == nextWard.id ? nextWard : item)
        .toList();
    _snapshot = _snapshot.copyWith(
      uiSummary: uiSummary.copyWith(wards: wards),
    );
  }

  void _setWardSyncState({
    required bool syncing,
    required double progress,
    required String status,
  }) {
    _isSyncingWard = syncing;
    _wardSyncProgress = progress;
    _wardSyncStatus = status;
    notifyListeners();
  }

  void _commit(String message, {FlashTone tone = FlashTone.success}) {
    setFlash(FlashMessage(tone: tone, text: message));
    notifyListeners();
    unawaited(_persist());
  }

  Future<void> _persist() => _localCache.saveSnapshot(_snapshot);

  @override
  void dispose() {
    _flashTimer?.cancel();
    super.dispose();
  }
}
