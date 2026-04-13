import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/app_snapshot.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/ward.dart';
import '../services/device_lab_service.dart';
import '../services/local_cache_service.dart';
import '../services/server_service.dart';
import '../sync/connector_adapter.dart';
import '../sync/sync_coordinator.dart';

class AppController extends ChangeNotifier {
  AppController._({
    required DeviceLabService deviceLab,
    required LocalCacheService localCache,
    required ServerService serverService,
    required SyncCoordinator syncCoordinator,
    required AppSnapshot snapshot,
    required ServerRuntimeState serverRuntime,
  })  : _localCache = localCache,
        _deviceLab = deviceLab,
        _serverService = serverService,
        _syncCoordinator = syncCoordinator,
        _snapshot = snapshot,
        _serverRuntime = serverRuntime;

  final LocalCacheService _localCache;
  final DeviceLabService _deviceLab;
  final ServerService _serverService;
  final SyncCoordinator _syncCoordinator;

  AppSnapshot _snapshot;
  ServerRuntimeState _serverRuntime;
  FlashMessage? _flash;
  Timer? _flashTimer;
  bool _isSyncingWard = false;
  double _wardSyncProgress = 0;
  String _wardSyncStatus = 'Ожидание синхронизации.';

  static Future<AppController> bootstrap() async {
    const deviceLab = DeviceLabService();
    final localCache = await LocalCacheService.create();
    final serverService = ServerService();
    final syncCoordinator = SyncCoordinator(serverService: serverService);
    final cachedSnapshot = localCache.loadSnapshot();
    final seed = AppSnapshot.seed();
    final snapshot = cachedSnapshot == null
        ? seed
        : cachedSnapshot.copyWith(
            permissionGrants: <String, bool>{
              ...deviceLab.defaultPermissionGrants,
              ...cachedSnapshot.permissionGrants,
            },
          );
    final runtime = await serverService.boot();

    final controller = AppController._(
      deviceLab: deviceLab,
      localCache: localCache,
      serverService: serverService,
      syncCoordinator: syncCoordinator,
      snapshot: snapshot,
      serverRuntime: runtime,
    );

    await controller._persist();
    return controller;
  }

  AppSnapshot get snapshot => _snapshot;
  FlashMessage? get flash => _flash;
  ServerRuntimeState get serverRuntime => _serverRuntime;
  List<ConnectorAdapter> get adapters => _syncCoordinator.adapters;
  List<DebugHostDevice> get hostDevices => _deviceLab.hostDevices;
  List<DebugWatchDevice> get debugWatches => _deviceLab.watches;
  DebugPlatform get activeDebugPlatform {
    if (kIsWeb) {
      return DebugPlatform.android;
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => DebugPlatform.ios,
      _ => DebugPlatform.android,
    };
  }

  String get activeDebugPlatformLabel =>
      activeDebugPlatform == DebugPlatform.ios ? 'iOS' : 'Android';

  List<DebugHostDevice> get activeHostDevices => hostDevices
      .where(
        (item) =>
            item.platform == activeDebugPlatform ||
            item.platform == DebugPlatform.shared,
      )
      .toList(growable: false);

  List<DebugWatchDevice> get activeDebugWatches => debugWatches
      .where(
        (item) =>
            item.platform == activeDebugPlatform ||
            item.platform == DebugPlatform.shared,
      )
      .toList(growable: false);

  Ward get selectedWard => _snapshot.selectedWard;
  DebugWatchDevice get selectedDebugWatch {
    final requested = _deviceLab.watchById(_snapshot.selectedDebugWatchId);
    if (requested.platform == activeDebugPlatform ||
        requested.platform == DebugPlatform.shared) {
      return requested;
    }

    return activeDebugWatches.isNotEmpty ? activeDebugWatches.first : requested;
  }

  DeviceBinding? get deviceBinding => _snapshot.deviceBinding;
  bool get isSyncingWard => _isSyncingWard;
  double get wardSyncProgress => _wardSyncProgress;
  String get wardSyncStatus => _wardSyncStatus;

  String get cacheStatus => 'SharedPreferences cache активен.';

  bool isPermissionGranted(String permissionId) {
    return _snapshot.permissionGrants[permissionId] ??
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

  List<DevicePermissionState> get selectedDebugPermissions =>
      permissionsForWatch(selectedDebugWatch);

  List<DevicePermissionState> get selectedDebugBlockingPermissions =>
      selectedDebugPermissions
          .where((item) => item.definition.required && !item.granted)
          .toList();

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
    _snapshot = _snapshot.copyWith(controlForm: next);
    _commit('Профиль носителя обновлён.');
  }

  void updateTrustForm(TrustForm next) {
    _snapshot = _snapshot.copyWith(trustForm: next);
    _commit('Права доверенного лица обновлены.');
  }

  void updateSettings(AppSettings next) {
    _snapshot = _snapshot.copyWith(settings: next);
    _commit('Настройки приложения сохранены.');
  }

  void selectWard(String wardId) {
    _snapshot = _snapshot.copyWith(selectedWardId: wardId);
    notifyListeners();
    unawaited(_persist());
  }

  void selectAdapter(String adapterId) {
    _snapshot = _snapshot.copyWith(selectedAdapterId: adapterId);
    _commit('Слой подключения переключён.');
  }

  void selectDebugWatch(String watchId) {
    _snapshot = _snapshot.copyWith(selectedDebugWatchId: watchId);
    notifyListeners();
    unawaited(_persist());
  }

  void togglePermissionGrant(String permissionId) {
    final next = <String, bool>{
      ..._deviceLab.defaultPermissionGrants,
      ..._snapshot.permissionGrants,
    };
    next[permissionId] = !(next[permissionId] ?? false);
    _snapshot = _snapshot.copyWith(permissionGrants: next);
    _commit('Permission state обновлён.');
  }

  void applyDebugWatch(String watchId) {
    final watch = _deviceLab.watchById(watchId);
    _snapshot = _snapshot.copyWith(
      selectedDebugWatchId: watch.id,
      selectedAdapterId: watch.recommendedAdapterId,
      controlForm: _snapshot.controlForm.copyWith(
        watchModel: watch.title,
        sourceType: watch.recommendedAdapterId,
      ),
      clearDeviceBinding: true,
    );
    _commit('Debug-профиль ${watch.title} применён к подключению.');
  }

  Future<void> connectSelectedAdapter() async {
    final missing = selectedDebugBlockingPermissions;
    if (missing.isNotEmpty) {
      final labels = missing.map((item) => item.definition.title).join(', ');
      _commit(
        'Нет обязательных разрешений: $labels. Пока не дадите доступ, добавить устройство нельзя.',
        tone: FlashTone.danger,
      );
      return;
    }
    final binding = await _syncCoordinator.connect(
      adapterId: _snapshot.selectedAdapterId,
      controlForm: _snapshot.controlForm,
    );
    _snapshot = _snapshot.copyWith(
      deviceBinding: binding,
      controlForm: _snapshot.controlForm.copyWith(
        watchModel: binding.watchModel,
      ),
    );
    _commit('Устройство подключено через ${binding.adapterLabel}.');
  }

  Future<void> refreshSelectedWard() async {
    if (_isSyncingWard) {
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
      adapterId: _snapshot.selectedAdapterId,
      ward: selectedWard,
      currentBinding: _snapshot.deviceBinding,
    );
    await Future<void>.delayed(const Duration(milliseconds: 120));
    _setWardSyncState(
      syncing: true,
      progress: 0.68,
      status: 'Передаём snapshot в локальный state и на server...',
    );
    final result = await resultFuture;
    _replaceWard(result.ward);
    _serverRuntime = ServerRuntimeState(
      ready: true,
      statusLine: result.serverStatus.statusLine,
      lastBootLabel: _serverRuntime.lastBootLabel,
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
      currentBinding: _snapshot.deviceBinding,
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
      wards: <Ward>[nextWard, ..._snapshot.wards],
      selectedWardId: nextId,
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

  void _replaceWard(Ward nextWard) {
    final wards = _snapshot.wards
        .map((item) => item.id == nextWard.id ? nextWard : item)
        .toList();
    _snapshot = _snapshot.copyWith(wards: wards);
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
