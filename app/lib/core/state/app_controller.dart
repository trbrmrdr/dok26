import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/app_snapshot.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/ward.dart';
import '../services/local_cache_service.dart';
import '../services/server_service.dart';
import '../sync/connector_adapter.dart';
import '../sync/sync_coordinator.dart';

class AppController extends ChangeNotifier {
  AppController._({
    required LocalCacheService localCache,
    required ServerService serverService,
    required SyncCoordinator syncCoordinator,
    required AppSnapshot snapshot,
    required ServerRuntimeState serverRuntime,
  })  : _localCache = localCache,
        _serverService = serverService,
        _syncCoordinator = syncCoordinator,
        _snapshot = snapshot,
        _serverRuntime = serverRuntime;

  final LocalCacheService _localCache;
  final ServerService _serverService;
  final SyncCoordinator _syncCoordinator;

  AppSnapshot _snapshot;
  ServerRuntimeState _serverRuntime;
  FlashMessage? _flash;
  Timer? _flashTimer;

  static Future<AppController> bootstrap() async {
    final localCache = await LocalCacheService.create();
    final serverService = ServerService();
    final syncCoordinator = SyncCoordinator(serverService: serverService);
    final snapshot = localCache.loadSnapshot() ?? AppSnapshot.seed();
    final runtime = await serverService.boot();

    final controller = AppController._(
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
  Ward get selectedWard => _snapshot.selectedWard;
  DeviceBinding? get deviceBinding => _snapshot.deviceBinding;

  String get cacheStatus => 'SharedPreferences cache активен.';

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

  Future<void> connectSelectedAdapter() async {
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
    final result = await _syncCoordinator.syncWard(
      adapterId: _snapshot.selectedAdapterId,
      ward: selectedWard,
      currentBinding: _snapshot.deviceBinding,
    );
    _replaceWard(result.ward);
    _serverRuntime = ServerRuntimeState(
      ready: true,
      statusLine: result.serverStatus.statusLine,
      lastBootLabel: _serverRuntime.lastBootLabel,
    );
    _commit('Mock sync завершён.');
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
