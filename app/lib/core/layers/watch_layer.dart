import 'package:flutter/foundation.dart';

import '../models/device_debug.dart';
import '../models/discovered_device.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/ward.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/platform_bridge_service.dart';
import '../runtime/runtime_data_core.dart';
import '../runtime/runtime_log.dart';
import '../sync/connector_adapter.dart';
import 'notifications_layer.dart';
import 'storage_layer.dart';

class WatchLayerContext {
  const WatchLayerContext({
    required this.deviceLab,
    required this.deviceScanService,
    required this.platformBridgeService,
    required this.storageContext,
    required this.readPrefsState,
    required this.readCurrentPlatform,
    required this.readHealthConnectAvailable,
    required this.readConnectedDevices,
    required this.readActiveDevice,
    required this.readSelectedWard,
    required this.readCurrentWardStorageId,
    required this.readIsSyncingWard,
    required this.readLatestVitalRecord,
    required this.readRecentVitalRecords,
    required this.readPulseSeries,
    required this.applyConnectedDevice,
    required this.persistDeviceStateRecord,
    required this.refreshLocalDatabaseState,
    required this.notificationsContext,
    required this.commit,
    required this.setFlash,
    required this.replaceWard,
    required this.setWardSyncState,
  });

  final DeviceLabService deviceLab;
  final DeviceScanService deviceScanService;
  final PlatformBridgeService platformBridgeService;
  final StorageLayerContext storageContext;
  final AppPrefsState Function() readPrefsState;
  final DebugPlatform Function() readCurrentPlatform;
  final bool Function() readHealthConnectAvailable;
  final List<DeviceBinding> Function() readConnectedDevices;
  final DeviceBinding? Function() readActiveDevice;
  final Ward Function() readSelectedWard;
  final String Function() readCurrentWardStorageId;
  final bool Function() readIsSyncingWard;
  final DeviceVitalRecord? Function() readLatestVitalRecord;
  final List<DeviceVitalRecord> Function() readRecentVitalRecords;
  final List<int> Function() readPulseSeries;
  final void Function(
    DeviceBinding binding, {
    bool shouldNotify,
  }) applyConnectedDevice;
  final Future<void> Function(
    DeviceBinding binding, {
    required String syncState,
    required String statusText,
    String? sourceAdapterId,
  }) persistDeviceStateRecord;
  final Future<void> Function() refreshLocalDatabaseState;
  final NotificationsLayerContext notificationsContext;
  final void Function(String message, {FlashTone tone}) commit;
  final void Function(FlashMessage? message) setFlash;
  final void Function(Ward nextWard) replaceWard;
  final void Function({
    required bool syncing,
    required double progress,
    required String status,
  }) setWardSyncState;
}

class WatchLayer {
  WatchLayer._();

  static Future<void> addTestDeviceForDebug(WatchLayerContext context) =>
      _WatchLayerRuntime(context).addTestDeviceForDebug();

  static Future<void> addScannedDevice(
    WatchLayerContext context,
    DiscoveredDevice device,
  ) =>
      _WatchLayerRuntime(context).addScannedDevice(device);

  static Future<DevicePairResult> pairDiscoveredDevice(
    WatchLayerContext context,
    DiscoveredDevice device,
  ) =>
      _WatchLayerRuntime(context).pairDiscoveredDevice(device);

  static Future<void> refreshActiveDeviceRuntimeState(
    WatchLayerContext context,
  ) =>
      _WatchLayerRuntime(context).refreshActiveDeviceRuntimeState();

  static Future<void> pairActiveDevice(WatchLayerContext context) =>
      _WatchLayerRuntime(context).pairActiveDevice();

  static Future<void> openActiveBleSession(WatchLayerContext context) =>
      _WatchLayerRuntime(context).openActiveBleSession();

  static Future<DeviceScanResult> startDeviceScan(WatchLayerContext context) =>
      _WatchLayerRuntime(context).startDeviceScan();

  static Future<void> openBluetoothSettings(WatchLayerContext context) =>
      _WatchLayerRuntime(context).openBluetoothSettings();

  static Future<void> refreshSelectedWard(WatchLayerContext context) =>
      _WatchLayerRuntime(context).refreshSelectedWard();
}

class _WatchLayerRuntime {
  const _WatchLayerRuntime(this.context);

  final WatchLayerContext context;

  AppPrefsState get _prefsState => context.readPrefsState();
  DeviceBinding? get _activeDevice => context.readActiveDevice();
  Ward get _selectedWard => context.readSelectedWard();
  String get _currentWardStorageId => context.readCurrentWardStorageId();
  DebugPlatform get _currentPlatform => context.readCurrentPlatform();

  Future<void> addTestDeviceForDebug() async {
    if (!kDebugMode) {
      return;
    }

    final watch = context.deviceLab.debugTestWatchForPlatform(_currentPlatform);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final recommendedAdapter =
        ConnectorRegistry.byId(watch.recommendedAdapterId);
    final binding = DeviceBinding(
      deviceId: 'test-${DateTime.now().millisecondsSinceEpoch}',
      adapterId: watch.recommendedAdapterId,
      adapterLabel: recommendedAdapter.label,
      layerLabel: _layerLabelForAdapter(recommendedAdapter),
      watchModel: watch.title,
      firmwareVersion: watch.firmware,
      isConnected: true,
      batteryPct: 95,
      statusText: 'Тестовое устройство добавлено вручную для debug-сборки.',
      platform: _currentPlatform == DebugPlatform.ios ? 'ios' : 'android',
      companionApp: watch.companionApp,
      bluetoothName: watch.bluetoothName,
      addedAtIso: nowIso,
      lastSyncAtIso: null,
      isTestDevice: true,
    );
    context.applyConnectedDevice(binding);
    context.commit('Тестовое устройство добавлено в runtime только для debug.');
  }

  Future<void> addScannedDevice(DiscoveredDevice device) async {
    final known = context.deviceLab.watchByModel(device.name);
    final adapterId = known?.recommendedAdapterId ?? 'vendor_sdk';
    final adapter = ConnectorRegistry.byId(adapterId);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final connectedDevices = context.readConnectedDevices();
    final existing =
        connectedDevices.where((item) => item.deviceId == device.deviceId);
    final previous = existing.isEmpty ? null : existing.first;

    final binding = DeviceBinding(
      deviceId: device.deviceId,
      adapterId: adapterId,
      adapterLabel: adapter.label,
      layerLabel: _layerLabelForAdapter(adapter),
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

    context.applyConnectedDevice(binding);
    await context.persistDeviceStateRecord(
      binding,
      syncState: 'device_added',
      statusText: binding.statusText,
    );
    await context.refreshLocalDatabaseState();
    context.commit('Реальное устройство ${binding.watchModel} добавлено.');
  }

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) async {
    final result =
        await context.deviceScanService.pairBleDevice(device.address);
    final pairedDevice = result.device ?? device;
    if (result.isSuccess) {
      await addScannedDevice(pairedDevice);
      return result;
    }

    context.setFlash(
      FlashMessage(
        tone: result.status == DevicePairStatus.error ||
                result.status == DevicePairStatus.failed ||
                result.status == DevicePairStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
    return result;
  }

  Future<void> refreshActiveDeviceRuntimeState() async {
    final current = _activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final probe = await context.deviceScanService.probeBleDevice(
      current.deviceId,
    );
    if (probe == null) {
      context.commit(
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

    context.applyConnectedDevice(nextBinding);
    await context.persistDeviceStateRecord(
      nextBinding,
      syncState: 'runtime_probe',
      statusText: nextBinding.statusText,
    );
    await context.refreshLocalDatabaseState();
    context.commit('Статус устройства ${nextBinding.watchModel} обновлён.');
  }

  Future<void> pairActiveDevice() async {
    final current = _activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final result = await context.deviceScanService.pairBleDevice(
      current.deviceId,
    );
    final pairedDevice = result.device;
    if (pairedDevice != null) {
      final nextBinding = current.copyWith(
        isConnected: pairedDevice.isConnected,
        bluetoothName: pairedDevice.name.trim().isEmpty
            ? current.bluetoothName
            : pairedDevice.name.trim(),
        statusText: _statusTextForDiscoveredDevice(
          pairedDevice,
          currentBinding: current,
        ),
      );
      context.applyConnectedDevice(nextBinding);
      await context.persistDeviceStateRecord(
        nextBinding,
        syncState: result.isSuccess ? 'paired' : 'pair_checked',
        statusText: nextBinding.statusText,
      );
      await context.refreshLocalDatabaseState();
    }

    if (result.isSuccess) {
      context.commit(result.message);
      return;
    }

    context.setFlash(
      FlashMessage(
        tone: result.status == DevicePairStatus.error ||
                result.status == DevicePairStatus.failed ||
                result.status == DevicePairStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
  }

  Future<void> openActiveBleSession() async {
    final current = _activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final result = await context.deviceScanService.openBleSession(
      current.deviceId,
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
      context.applyConnectedDevice(nextBinding);
      await context.persistDeviceStateRecord(
        nextBinding,
        syncState: 'gatt_inventory_ready',
        statusText: nextBinding.statusText,
      );
      await context.refreshLocalDatabaseState();
      context.commit(
        'BLE-сессия завершена: найдено ${result.serviceCount} services и ${result.characteristicCount} characteristics.',
      );
      return;
    }

    context.setFlash(
      FlashMessage(
        tone: result.status == DeviceSessionStatus.error ||
                result.status == DeviceSessionStatus.failed ||
                result.status == DeviceSessionStatus.timeout
            ? FlashTone.danger
            : FlashTone.info,
        text: result.message,
      ),
    );
  }

  Future<DeviceScanResult> startDeviceScan() async {
    final result = await context.deviceScanService.scanNearbyDevices();
    context.setFlash(
      FlashMessage(
        tone: result.status == DeviceScanStatus.ok
            ? FlashTone.success
            : FlashTone.info,
        text: result.message,
      ),
    );
    return result;
  }

  Future<void> openBluetoothSettings() async {
    final opened = await context.deviceScanService.openBluetoothSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть системные настройки Bluetooth.',
        tone: FlashTone.danger,
      );
      return;
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки Bluetooth открыты.',
      ),
    );
  }

  Future<void> refreshSelectedWard() async {
    if (context.readIsSyncingWard()) {
      return;
    }

    final currentBinding = _activeDevice;
    if (currentBinding == null) {
      if (_currentPlatform == DebugPlatform.android &&
          _prefsState.settings.healthConnectEnabled &&
          context.readHealthConnectAvailable()) {
        runtimeLog(
          'watch',
          'No active BLE device. Switching refresh flow to system-only Health Connect path.',
        );
        await _refreshSelectedWardFromAndroidHealthOnly();
        return;
      }
      context.commit(
        'Сначала добавьте и активируйте устройство.',
        tone: FlashTone.danger,
      );
      return;
    }

    final adapter = ConnectorRegistry.byId(currentBinding.adapterId);

    if (!currentBinding.isTestDevice &&
        _currentPlatform == DebugPlatform.android &&
        (currentBinding.adapterId == 'vendor_sdk' ||
            currentBinding.adapterId == 'health_layer')) {
      if (!_prefsState.settings.healthConnectEnabled &&
          !_prefsState.settings.bleEnabled) {
        context.commit(
          'Watch collectors disabled by server/local settings.',
          tone: FlashTone.info,
        );
        return;
      }
      await _refreshSelectedWardFromAndroidCollectors(currentBinding);
      return;
    }

    if (!currentBinding.isTestDevice && !adapter.productionReady) {
      if (_prefsState.settings.notifyManualSyncNeeded) {
        final marker = '${currentBinding.deviceId}:${currentBinding.adapterId}';
        await NotificationsLayer.notifyEventIfAllowed(
          context.notificationsContext,
          key: 'manual_sync_needed',
          marker: marker,
          title: 'Watch Guard',
          body:
              'Для ${currentBinding.watchModel} живой sync-коннектор ещё не подключён. Нужен рабочий vendor/health adapter.',
          notificationId: 8803,
          minMinutes: 15,
        );
      }
      context.commit(
        'Для "${currentBinding.watchModel}" реальный sync-коннектор ещё не подключён. Пока доступны только подсказки и runtime-подготовка.',
        tone: FlashTone.danger,
      );
      return;
    }

    context.setWardSyncState(
      syncing: true,
      progress: 0.08,
      status: 'Проверяем канал и состояние часов...',
    );
    await Future<void>.delayed(const Duration(milliseconds: 140));
    context.setWardSyncState(
      syncing: true,
      progress: 0.32,
      status: 'Считываем последние витальные показатели...',
    );

    await Future<void>.delayed(const Duration(milliseconds: 120));
    context.setWardSyncState(
      syncing: true,
      progress: 0.68,
      status: 'Сохраняем локальный snapshot без сервера...',
    );
    final payload = await adapter.fetchLatest(_selectedWard);
    final nextWard = _selectedWard.copyWith(
      id: _currentWardStorageId,
      online: true,
      lastPulse: payload.lastPulse,
      spo2: payload.spo2,
      batteryPct: payload.batteryPct,
      syncAge: payload.sampleAge,
      locationAge: payload.locationAge,
      note: payload.note,
      pulseHistory: <int>[
        ..._selectedWard.pulseHistory.skip(1),
        payload.lastPulse
      ],
    );
    final nextBinding = currentBinding.copyWith(
      batteryPct: nextWard.batteryPct,
      lastSyncAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    context.applyConnectedDevice(nextBinding, shouldNotify: false);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final vitalRecord = DeviceVitalRecord(
      id: 'vital-${DateTime.now().microsecondsSinceEpoch}',
      wardId: _currentWardStorageId,
      deviceId: nextBinding.deviceId,
      sourceAdapterId: nextBinding.adapterId,
      measuredAtIso: nowIso,
      receivedAtIso: nowIso,
      pulse: nextWard.lastPulse,
      spo2: nextWard.spo2,
      batteryPct: nextWard.batteryPct,
      sourcePackageName: '',
      sourceLabel: '',
      uploadState: 'queued',
    );
    await StorageLayer.insertVital(context.storageContext, vitalRecord);
    await context.persistDeviceStateRecord(
      nextBinding,
      syncState: 'local_sync_saved',
      statusText: payload.note,
    );
    await context.refreshLocalDatabaseState();
    context.replaceWard(nextWard);
    context.setWardSyncState(
      syncing: true,
      progress: 1,
      status: 'Последнее обновление: ${nextWard.syncAge}.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));
    context.setWardSyncState(
      syncing: false,
      progress: 1,
      status: 'Последнее обновление: ${nextWard.syncAge}.',
    );
    if (_prefsState.settings.notifyNewData) {
      final marker = nextBinding.lastSyncAtIso;
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'watch_new_data',
        marker: marker,
        title: 'Watch Guard',
        body:
            'Локальный sync завершён: pulse ${nextWard.lastPulse}, SpO2 ${nextWard.spo2}, battery ${nextWard.batteryPct}%.',
        notificationId: 8804,
        minMinutes: 2,
      );
    }
    context.commit(
      'Данные часов обновлены. Pulse ${nextWard.lastPulse}, SpO2 ${nextWard.spo2}, battery ${nextWard.batteryPct}%.',
    );
  }

  Future<void> _refreshSelectedWardFromAndroidCollectors(
    DeviceBinding currentBinding,
  ) async {
    context.setWardSyncState(
      syncing: true,
      progress: 0.12,
      status: 'Запускаем Android watch collectors...',
    );
    final l1Result = _prefsState.settings.healthConnectEnabled
        ? await context.deviceScanService.collectSystemHealthMetrics(
            maxLookbackHours: 24,
            expandLookback: true,
          )
        : DeviceMetricsResult.error(
            'Health Connect module disabled by policy.',
          );
    final l2Result = _prefsState.settings.bleEnabled
        ? await context.deviceScanService.collectBleMetrics(
            currentBinding.deviceId,
          )
        : DeviceMetricsResult.error('BLE module disabled by policy.');
    final collectorMessage = _collectorSyncMessage(
      currentBinding,
      l1Result,
      l2Result,
    );
    final collectorSnapshot = RuntimeDataCore.buildCollectorSyncSnapshot(
      currentBinding: currentBinding,
      systemResult: l1Result,
      bleResult: l2Result,
      statusTextOverride: collectorMessage,
    );
    final combinedMessage = collectorSnapshot.combinedMessage;
    final nextBinding = collectorSnapshot.nextBinding;
    context.applyConnectedDevice(nextBinding, shouldNotify: false);
    final l1RowCount = await _persistAndroidSystemHealthMetrics(
      currentBinding,
      l1Result,
    );
    final l2RowCount = await _persistAndroidBleMetrics(
      currentBinding,
      l2Result,
    );
    final totalRowCount = l1RowCount + l2RowCount;
    await context.persistDeviceStateRecord(
      nextBinding,
      syncState: totalRowCount > 0
          ? 'collectors_saved'
          : (l1Result.isSuccess || l2Result.isSuccess)
              ? 'collectors_partial'
              : 'collectors_empty',
      sourceAdapterId: totalRowCount > 0
          ? 'android_collectors'
          : (l2Result.hasAnyMetrics
              ? 'android_ble_metrics'
              : 'android_health_layer'),
      statusText: combinedMessage,
    );

    if (!l1Result.isSuccess && !l2Result.isSuccess) {
      await context.refreshLocalDatabaseState();
      context.setWardSyncState(
        syncing: false,
        progress: 0,
        status: combinedMessage,
      );
      context.commit(
        combinedMessage,
        tone: FlashTone.info,
      );
      return;
    }
    await context.refreshLocalDatabaseState();

    final latestVital = context.readLatestVitalRecord();
    final nextWard = _selectedWard.copyWith(
      id: _currentWardStorageId,
      online: true,
      lastPulse: latestVital != null && latestVital.pulse > 0
          ? latestVital.pulse
          : _selectedWard.lastPulse,
      spo2: latestVital != null && latestVital.spo2 > 0
          ? latestVital.spo2
          : _selectedWard.spo2,
      batteryPct: l2Result.batteryPct ?? currentBinding.batteryPct,
      syncAge: totalRowCount > 0 ? 'только что' : 'частичный sync',
      locationAge: _selectedWard.locationAge,
      note: combinedMessage,
      pulseHistory: context.readPulseSeries().take(7).toList(growable: false),
    );
    context.replaceWard(nextWard);
    context.setWardSyncState(
      syncing: false,
      progress: 1,
      status: combinedMessage,
    );

    if (_prefsState.settings.notifyNewData && totalRowCount > 0) {
      final marker = nextBinding.lastSyncAtIso;
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'watch_new_data',
        marker: marker,
        title: 'Watch Guard',
        body: combinedMessage,
        notificationId: 8804,
        minMinutes: 2,
      );
    }

    context.commit(
      totalRowCount > 0
          ? 'Данные часов обновлены. Сохранено $totalRowCount новых sample-записей.'
          : combinedMessage,
      tone: totalRowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<void> _refreshSelectedWardFromAndroidHealthOnly() async {
    if (!_prefsState.settings.healthConnectEnabled) {
      context.commit(
        'Health Connect disabled by server/local settings.',
        tone: FlashTone.info,
      );
      return;
    }
    context.setWardSyncState(
      syncing: true,
      progress: 0.12,
      status: 'Запускаем системный Health Connect collector...',
    );

    final result = await context.deviceScanService.collectSystemHealthMetrics(
      maxLookbackHours: 24,
      expandLookback: true,
    );
    runtimeLog(
      'watch',
      'System-only Health Connect sync finished with status=${result.status.name}, sampledAt=${result.sampledAtIso}, message=${result.message}',
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final rowCount = await RuntimeDataCore.persistMetricSeries(
          MetricPersistenceOptions(
            storageContext: context.storageContext,
            wardId: _currentWardStorageId,
            deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
            result: result,
            sourceAdapterId: 'android_health_layer',
            idPrefix: 'system-only-metric',
            nowIso: nowIso,
            initialPulse: _selectedWard.lastPulse,
            initialSpo2: _selectedWard.spo2,
            initialBattery: 0,
          ),
        ) +
        await RuntimeDataCore.persistSupplementalMetrics(
          storageContext: context.storageContext,
          wardId: _currentWardStorageId,
          deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
          sourceAdapterId: 'android_health_layer',
          result: result,
          idPrefix: 'system-only-metric',
          nowIso: nowIso,
        );

    await context.persistDeviceStateRecord(
      _systemHealthBinding(
        sampledAtIso: result.sampledAtIso,
        statusText: result.message,
      ),
      syncState: rowCount > 0
          ? 'system_health_saved'
          : result.status == DeviceMetricsStatus.rateLimited
              ? 'system_health_rate_limited'
              : result.isSuccess
                  ? 'system_health_empty'
                  : 'system_health_failed',
      sourceAdapterId: 'android_health_layer',
      statusText: result.message,
    );
    await context.refreshLocalDatabaseState();

    context.setWardSyncState(
      syncing: false,
      progress: rowCount > 0 ? 1 : 0,
      status: result.message,
    );
    context.commit(
      rowCount > 0
          ? 'Health Connect обновлён. Сохранено $rowCount новых sample-записей.'
          : result.message,
      tone: rowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<int> _persistAndroidSystemHealthMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final selectedWard = _selectedWard;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: context.storageContext,
        wardId: _currentWardStorageId,
        deviceId: currentBinding.deviceId,
        result: result,
        sourceAdapterId: 'android_health_layer',
        idPrefix: 'system-metric',
        nowIso: nowIso,
        initialPulse: selectedWard.lastPulse,
        initialSpo2: selectedWard.spo2,
        initialBattery: currentBinding.batteryPct,
      ),
    );
    final metricRows = await RuntimeDataCore.persistSupplementalMetrics(
      storageContext: context.storageContext,
      wardId: _currentWardStorageId,
      deviceId: currentBinding.deviceId,
      sourceAdapterId: 'android_health_layer',
      result: result,
      idPrefix: 'system-metric',
      nowIso: nowIso,
    );
    return vitalRows + metricRows;
  }

  Future<int> _persistAndroidBleMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final recentVitalRecords = context.readRecentVitalRecords();
    final selectedWard = _selectedWard;
    final existingVital = recentVitalRecords
        .where((item) => item.deviceId == currentBinding.deviceId)
        .cast<DeviceVitalRecord?>()
        .firstOrNull;
    return RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: context.storageContext,
        wardId: _currentWardStorageId,
        deviceId: currentBinding.deviceId,
        result: result,
        sourceAdapterId: 'android_ble_metrics',
        idPrefix: 'ble-metric',
        nowIso: DateTime.now().toUtc().toIso8601String(),
        initialPulse: existingVital?.pulse ?? selectedWard.lastPulse,
        initialSpo2: existingVital?.spo2 ?? selectedWard.spo2,
        initialBattery: currentBinding.batteryPct,
      ),
    );
  }

  String _collectorSyncMessage(
    DeviceBinding binding,
    DeviceMetricsResult l1Result,
    DeviceMetricsResult l2Result,
  ) {
    final hasL1Metrics =
        l1Result.samples.any((sample) => sample.hasAnyMetric) ||
            l1Result.heartRate != null ||
            l1Result.spo2 != null ||
            l1Result.steps != null ||
            l1Result.activeCaloriesKcal != null ||
            l1Result.totalCaloriesKcal != null;
    final hasL2Metrics =
        l2Result.samples.any((sample) => sample.hasAnyMetric) ||
            l2Result.heartRate != null ||
            l2Result.spo2 != null ||
            l2Result.batteryPct != null;
    if (hasL1Metrics || hasL2Metrics) {
      return RuntimeDataCore.combinedCollectorMessage(l1Result, l2Result);
    }

    final identity =
        '${binding.watchModel} ${binding.bluetoothName} ${binding.companionApp}'
            .toLowerCase();
    final xiaomiFlow = identity.contains('redmi') ||
        identity.contains('xiaomi') ||
        identity.contains('mi watch') ||
        identity.contains('mi fit') ||
        identity.contains('mi fitness');
    if (xiaomiFlow) {
      if (!context.readHealthConnectAvailable()) {
        return 'Mi Fit / Mi Fitness показал sync, но Health Connect на этом Android не найден. Для Xiaomi/Redmi без Health Connect данные будут собираться плохо или не придут в приложение.';
      }
      return 'Mi Fit / Mi Fitness показал sync, но Health Connect ещё не дал нашему приложению пригодных записей. Проверь доступ к Heart Rate, Oxygen и Steps для Watch Guard.';
    }

    final l1Message = l1Result.message.trim();
    final l2Message = l2Result.message.trim();
    if (l1Message.isNotEmpty || l2Message.isNotEmpty) {
      return RuntimeDataCore.combinedCollectorMessage(l1Result, l2Result);
    }
    return 'Collectors отработали, но новых метрик не дали. Проверь Bluetooth, разрешения и открой companion app часов прямо перед sync.';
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

    final profile = context.deviceLab.watchByModel(watchModel);
    final companionHint = profile?.companionApp.trim().isNotEmpty == true
        ? ' Дальше можно сопоставлять GATT со схемой ${profile!.companionApp}.'
        : '';
    return 'BLE-сессия завершена. Снят GATT inventory: ${result.serviceCount} services, ${result.characteristicCount} characteristics.$companionHint';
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

  String _layerLabelForAdapter(ConnectorAdapter adapter) {
    return switch (adapter.layer) {
      ConnectorLayer.healthLayer => 'L1 · Health layer',
      ConnectorLayer.vendorSdk => 'L2 · Vendor SDK',
      ConnectorLayer.internalCompanion => 'L3 · Internal companion',
    };
  }

  DeviceBinding _systemHealthBinding({
    required String? sampledAtIso,
    required String statusText,
  }) {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final watchModel = _prefsState.controlForm.watchModel.trim();
    return DeviceBinding(
      deviceId: RuntimeDataCore.systemHealthVirtualDeviceId,
      adapterId: 'health_layer',
      adapterLabel: 'Health Layer',
      layerLabel: 'L1 · Health layer',
      watchModel: watchModel.isEmpty ? 'Health Connect' : watchModel,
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
