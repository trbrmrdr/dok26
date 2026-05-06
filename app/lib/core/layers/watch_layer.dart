import '../models/device_debug.dart';
import '../models/discovered_device.dart';
import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/ward.dart';
import '../models/watch_device_rules.dart';
import '../services/device_lab_service.dart';
import '../services/device_scan_service.dart';
import '../services/platform_bridge_service.dart';
import '../services/zepp_app_sdk_service.dart';
import '../runtime/runtime_data_core.dart';
import '../runtime/runtime_log.dart';
import '../sync/connector_adapter.dart';
import 'notifications_layer.dart';
import 'storage_layer.dart';

part 'watch_layer_auto_check.dart';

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

  static Future<void> autoCheckWatchLayers(WatchLayerContext context) =>
      _WatchLayerRuntime(context).autoCheckWatchLayers();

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
  static const ZeppAppSdkService _zeppAppSdkService = ZeppAppSdkService();

  AppPrefsState get _prefsState => context.readPrefsState();
  DeviceBinding? get _activeDevice => context.readActiveDevice();
  Ward get _selectedWard => context.readSelectedWard();
  String get _currentWardStorageId => context.readCurrentWardStorageId();
  DebugPlatform get _currentPlatform => context.readCurrentPlatform();

  Future<void> addScannedDevice(DiscoveredDevice device) async {
    final known = context.deviceLab.watchByModel(device.name);
    final adapterId = known?.recommendedAdapterId ?? 'vendor_sdk';
    final adapter = ConnectorRegistry.byId(adapterId);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final connectedDevices = context.readConnectedDevices();
    final existing =
        connectedDevices.where((item) => item.deviceId == device.deviceId);
    final previous = existing.isEmpty ? null : existing.first;
    runtimeLog(
      'watch',
      'Device layer add: ${_discoveredDeviceLabel(device)}, selectedLayer=${WatchDeviceRules.layerLabelForAdapter(adapter)}, adapter=$adapterId, companion=${known?.companionApp ?? previous?.companionApp ?? 'none'}.',
    );

    final binding = DeviceBinding(
      deviceId: device.deviceId,
      adapterId: adapterId,
      adapterLabel: adapter.label,
      layerLabel: WatchDeviceRules.layerLabelForAdapter(adapter),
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
    runtimeLog(
      'watch',
      'Device layer pair start: ${_discoveredDeviceLabel(device)}.',
    );
    final result =
        await context.deviceScanService.pairBleDevice(device.address);
    runtimeLog(
      'watch',
      'Device layer pair result: status=${result.status.name}, device=${result.device == null ? 'none' : _discoveredDeviceLabel(result.device!)}, missing=${_missingPermissionsLabel(result.missingPermissions)}. ${result.message}',
    );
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
      runtimeLog(
        'watch',
        'Device layer probe skipped: activeDevice=${current?.deviceId ?? 'none'}.',
      );
      return;
    }

    runtimeLog(
      'watch',
      'Device layer probe start: device=${current.deviceId}, model=${current.watchModel}, adapter=${current.adapterId}.',
    );
    final probe = await context.deviceScanService.probeBleDevice(
      current.deviceId,
    );
    if (probe == null) {
      runtimeLog(
        'watch',
        'Device layer probe result: no runtime state returned for device=${current.deviceId}.',
      );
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
    runtimeLog(
      'watch',
      'Device layer probe result: ${_discoveredDeviceLabel(probe)}, connected=${probe.isConnected}, bonded=${probe.isBonded}, connectable=${probe.isConnectable ?? false}, rssi=${probe.rssi ?? 'n/a'}.',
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

  Future<void> autoCheckWatchLayers() => _WatchAutoCheckFlow(this).run();

  Future<void> pairActiveDevice() async {
    final current = _activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      runtimeLog(
        'watch',
        'Device layer active pair skipped: activeDevice=${current?.deviceId ?? 'none'}.',
      );
      return;
    }

    runtimeLog(
      'watch',
      'Device layer active pair start: device=${current.deviceId}, model=${current.watchModel}, adapter=${current.adapterId}.',
    );
    final result = await context.deviceScanService.pairBleDevice(
      current.deviceId,
    );
    runtimeLog(
      'watch',
      'Device layer active pair result: status=${result.status.name}, missing=${_missingPermissionsLabel(result.missingPermissions)}. ${result.message}',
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
      runtimeLog(
        'watch',
        'Device layer BLE session skipped: activeDevice=${current?.deviceId ?? 'none'}.',
      );
      return;
    }

    runtimeLog(
      'watch',
      'Device layer BLE session start: device=${current.deviceId}, model=${current.watchModel}, adapter=${current.adapterId}.',
    );
    final result = await context.deviceScanService.openBleSession(
      current.deviceId,
    );
    runtimeLog(
      'watch',
      'Device layer BLE session result: status=${result.status.name}, services=${result.serviceCount}, characteristics=${result.characteristicCount}, missing=${_missingPermissionsLabel(result.missingPermissions)}. ${result.message}',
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
    runtimeLog(
      'watch',
      'Device layer scan start: platform=${_currentPlatform.name}, selectedAdapter=${_prefsState.controlForm.sourceType}.',
    );
    final result = await context.deviceScanService.scanNearbyDevices();
    runtimeLog(
      'watch',
      'Device layer scan result: status=${result.status.name}, devices=${result.devices.length}, missing=${_missingPermissionsLabel(result.missingPermissions)}. ${_scanDevicesSummary(result)} ${result.message}',
    );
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
    runtimeLog('watch', 'Device layer open Bluetooth settings requested.');
    final opened = await context.deviceScanService.openBluetoothSettings();
    runtimeLog(
      'watch',
      'Device layer open Bluetooth settings result: opened=$opened.',
    );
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

  Future<void> refreshSelectedWard({bool allowWhileSyncing = false}) async {
    if (!allowWhileSyncing && context.readIsSyncingWard()) {
      runtimeLog(
        'health',
        'Refresh skipped because another watch/health sync is already running.',
      );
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
        runtimeLog(
          'health',
          'Health-only sync selected: activeDevice=none, healthConnectEnabled=${_prefsState.settings.healthConnectEnabled}, healthConnectAvailable=${context.readHealthConnectAvailable()}.',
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
        WatchDeviceRules.shouldUseHaylouFitCloudSdk(currentBinding)) {
      await _refreshSelectedWardFromHaylouFitCloudSdk(currentBinding);
      return;
    }

    if (!currentBinding.isTestDevice &&
        currentBinding.adapterId == 'zepp_app_sdk') {
      await _refreshSelectedWardFromZeppLayers(currentBinding);
      return;
    }

    if (!currentBinding.isTestDevice &&
        _currentPlatform == DebugPlatform.android &&
        (currentBinding.adapterId == 'vendor_sdk' ||
            currentBinding.adapterId == 'health_layer')) {
      runtimeLog(
        'health',
        'Android collectors selected: device=${currentBinding.deviceId}, model=${currentBinding.watchModel}, adapter=${currentBinding.adapterId}, healthEnabled=${_prefsState.settings.healthConnectEnabled}, bleEnabled=${_prefsState.settings.bleEnabled}.',
      );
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
      syncing: false,
      progress: 0,
      status: 'На текущей платформе нет подключённого реального collector.',
    );
    context.commit(
      'Реальный collector для "${currentBinding.watchModel}" на текущей платформе не подключён. Данные не записаны.',
      tone: FlashTone.info,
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
    runtimeLog(
      'health',
      'Collectors start: Health Connect enabled=${_prefsState.settings.healthConnectEnabled}, BLE enabled=${_prefsState.settings.bleEnabled}, device=${currentBinding.deviceId}.',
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
    runtimeLog(
      'health',
      'Health Connect collector result: ${_metricsResultDebugLine(l1Result)}',
    );
    runtimeLog(
      'watch',
      'BLE metrics collector result: ${_metricsResultDebugLine(l2Result)}',
    );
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
    runtimeLog(
      'health',
      'Collectors persisted: healthRows=$l1RowCount, bleRows=$l2RowCount, totalRows=$totalRowCount, message=$combinedMessage',
    );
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
          ? 'Данные часов обновлены. Сохранено $totalRowCount новых измерений.'
          : combinedMessage,
      tone: totalRowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<void> _refreshSelectedWardFromHaylouFitCloudSdk(
    DeviceBinding currentBinding,
  ) async {
    if (!_prefsState.settings.bleEnabled) {
      context.commit(
        'Haylou/FitCloud SDK sync disabled by server/local BLE settings.',
        tone: FlashTone.info,
      );
      return;
    }

    context.setWardSyncState(
      syncing: true,
      progress: 0.14,
      status: 'Запрашиваем Haylou/FitCloud SDK sync...',
    );
    runtimeLog(
      'watch',
      'Haylou FitCloud SDK start: device=${_shortDeviceId(currentBinding.deviceId)}, model=${currentBinding.watchModel}, adapter=${currentBinding.adapterId}.',
    );

    final sdkResult = await context.deviceScanService
        .collectHaylouFitCloudMetrics(currentBinding.deviceId);
    runtimeLog(
      'watch',
      'Haylou FitCloud SDK result: ${_metricsResultDebugLine(sdkResult)}',
    );

    final sdkRowCount = await _persistHaylouFitCloudSdkMetrics(
      currentBinding,
      sdkResult,
    );

    var genericBleResult = DeviceMetricsResult.error(
      sdkRowCount > 0 || _resultHasAnyMetrics(sdkResult)
          ? 'Generic BLE fallback skipped: Haylou/FitCloud SDK уже вернул данные.'
          : 'Generic BLE fallback не запускался.',
    );
    var genericBleRowCount = 0;
    if (sdkRowCount == 0 && !_resultHasAnyMetrics(sdkResult)) {
      context.setWardSyncState(
        syncing: true,
        progress: 0.48,
        status: 'Haylou SDK не дал данных, пробуем generic BLE fallback...',
      );
      genericBleResult = await context.deviceScanService.collectBleMetrics(
        currentBinding.deviceId,
      );
      runtimeLog(
        'watch',
        'Haylou generic BLE fallback result: ${_metricsResultDebugLine(genericBleResult)}',
      );
      genericBleRowCount = await _persistAndroidBleMetrics(
        currentBinding,
        genericBleResult,
      );
    }

    var healthResult = DeviceMetricsResult.error(
      context.readHealthConnectAvailable()
          ? 'Health Connect fallback skipped: L2 collector уже вернул данные или fallback не нужен.'
          : 'Health Connect fallback unavailable on this Android device.',
    );
    var healthRowCount = 0;
    if (sdkRowCount + genericBleRowCount == 0 &&
        _prefsState.settings.healthConnectEnabled &&
        context.readHealthConnectAvailable()) {
      context.setWardSyncState(
        syncing: true,
        progress: 0.72,
        status: 'Проверяем Health Connect fallback для Haylou...',
      );
      healthResult = await context.deviceScanService.collectSystemHealthMetrics(
        maxLookbackHours: 24,
        expandLookback: true,
      );
      if (!_isHaylouHealthConnectFallbackAllowed(healthResult)) {
        final rejectedMessage =
            _haylouHealthConnectFallbackRejectedMessage(healthResult);
        runtimeLog('health', rejectedMessage);
        healthResult = DeviceMetricsResult.error(rejectedMessage);
      }
      runtimeLog(
        'health',
        'Haylou Health Connect fallback result: ${_metricsResultDebugLine(healthResult)}',
      );
      if (healthResult.isSuccess) {
        healthRowCount = await _persistAndroidSystemHealthMetrics(
          currentBinding,
          healthResult,
        );
      }
    }

    final totalRowCount = sdkRowCount + genericBleRowCount + healthRowCount;
    final combinedMessage = _haylouFitCloudSyncMessage(
      sdkResult: sdkResult,
      genericBleResult: genericBleResult,
      healthResult: healthResult,
    );
    final latestSyncIso = _latestSyncIsoFromResults(
      <DeviceMetricsResult>[sdkResult, genericBleResult, healthResult],
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final nextBinding = currentBinding.copyWith(
      isConnected: sdkResult.isSuccess ||
          (genericBleResult.device?.isConnected ?? currentBinding.isConnected),
      bluetoothName: genericBleResult.device?.name.trim().isNotEmpty == true
          ? genericBleResult.device!.name.trim()
          : currentBinding.bluetoothName,
      batteryPct: sdkResult.batteryPct ??
          genericBleResult.batteryPct ??
          currentBinding.batteryPct,
      statusText: combinedMessage,
      lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
      gattServices: genericBleResult.services.isNotEmpty
          ? RuntimeDataCore.mapGattServices(genericBleResult.services)
          : currentBinding.gattServices,
    );
    context.applyConnectedDevice(nextBinding, shouldNotify: false);
    await context.persistDeviceStateRecord(
      nextBinding,
      syncState: _syncStateForHaylouSync(
        sdkRowCount: sdkRowCount,
        genericBleRowCount: genericBleRowCount,
        healthRowCount: healthRowCount,
        sdkResult: sdkResult,
        genericBleResult: genericBleResult,
        healthResult: healthResult,
      ),
      sourceAdapterId: _sourceAdapterIdForHaylouSync(
        sdkRowCount: sdkRowCount,
        genericBleRowCount: genericBleRowCount,
        healthRowCount: healthRowCount,
      ),
      statusText: combinedMessage,
    );
    await context.refreshLocalDatabaseState();

    final latestVital = context.readLatestVitalRecord();
    final nextWard = _selectedWard.copyWith(
      id: _currentWardStorageId,
      online: sdkResult.isSuccess || genericBleResult.isSuccess,
      lastPulse: latestVital != null && latestVital.pulse > 0
          ? latestVital.pulse
          : _selectedWard.lastPulse,
      spo2: latestVital != null && latestVital.spo2 > 0
          ? latestVital.spo2
          : _selectedWard.spo2,
      batteryPct: sdkResult.batteryPct ??
          genericBleResult.batteryPct ??
          currentBinding.batteryPct,
      syncAge: totalRowCount > 0 ? 'только что' : 'ожидаем Haylou SDK data',
      locationAge: _selectedWard.locationAge,
      note: combinedMessage,
      pulseHistory: context.readPulseSeries().take(7).toList(growable: false),
    );
    context.replaceWard(nextWard);
    context.setWardSyncState(
      syncing: false,
      progress: totalRowCount > 0 ? 1 : 0,
      status: combinedMessage,
    );

    if (_prefsState.settings.notifyNewData && totalRowCount > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body: combinedMessage,
        notificationId: 8804,
        minMinutes: 2,
      );
    }

    context.commit(
      totalRowCount > 0
          ? _haylouSavedMessage(
              sdkRowCount: sdkRowCount,
              genericBleRowCount: genericBleRowCount,
              healthRowCount: healthRowCount,
              totalRowCount: totalRowCount,
            )
          : combinedMessage,
      tone: totalRowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<void> _refreshSelectedWardFromZeppLayers(
    DeviceBinding currentBinding,
  ) async {
    context.setWardSyncState(
      syncing: true,
      progress: 0.12,
      status: 'Проверяем Zepp/Amazfit через Health Connect...',
    );
    runtimeLog(
      'watch',
      'Zepp/Amazfit multi-layer sync start: device=${_shortDeviceId(currentBinding.deviceId)}, model=${currentBinding.watchModel}, healthEnabled=${_prefsState.settings.healthConnectEnabled}, healthAvailable=${context.readHealthConnectAvailable()}.',
    );

    var healthResult = DeviceMetricsResult.error(
      _zeppHealthConnectSkippedMessage(),
    );
    var healthRowCount = 0;
    final healthConnectAttempted = _currentPlatform == DebugPlatform.android &&
        _prefsState.settings.healthConnectEnabled &&
        context.readHealthConnectAvailable();
    if (healthConnectAttempted) {
      healthResult = await context.deviceScanService.collectSystemHealthMetrics(
        maxLookbackHours: 24,
        expandLookback: true,
      );
      healthResult = _zeppHealthConnectMetricsOnly(healthResult);
      runtimeLog(
        'health',
        'Zepp Health Connect route result: ${_metricsResultDebugLine(healthResult)}',
      );
      if (healthResult.isSuccess) {
        healthRowCount = await _persistAndroidSystemHealthMetrics(
          currentBinding,
          healthResult,
        );
      }
    } else {
      runtimeLog('health', healthResult.message);
    }

    context.setWardSyncState(
      syncing: true,
      progress: 0.56,
      status: 'Проверяем прямой Zepp SDK/API слой...',
    );
    final sdkResult = await _zeppAppSdkService.collectLatest(
      deviceId: currentBinding.deviceId,
      watchModel: currentBinding.watchModel,
      maxLookbackHours: 24,
    );
    runtimeLog(
      'health',
      'Zepp SDK/API collector result: ${_metricsResultDebugLine(sdkResult)}',
    );

    final sdkRowCount = await _persistZeppAppSdkMetrics(
      currentBinding,
      sdkResult,
    );
    final totalRowCount = healthRowCount + sdkRowCount;
    final healthHasHr = _resultHasHeartRate(healthResult);
    final sdkHasHr = _resultHasHeartRate(sdkResult);
    final hasHr = healthHasHr || sdkHasHr;
    final combinedMessage = _zeppLayerSyncMessage(
      healthResult: healthResult,
      sdkResult: sdkResult,
      healthRowCount: healthRowCount,
      sdkRowCount: sdkRowCount,
      healthConnectAttempted: healthConnectAttempted,
    );
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final latestSyncIso = _latestSyncIsoFromResults(
      <DeviceMetricsResult>[healthResult, sdkResult],
    );
    final nextBinding = currentBinding.copyWith(
      isConnected: healthResult.isSuccess || sdkResult.isSuccess,
      batteryPct: sdkResult.batteryPct ??
          healthResult.batteryPct ??
          currentBinding.batteryPct,
      statusText: combinedMessage,
      lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
    );
    context.applyConnectedDevice(nextBinding, shouldNotify: false);
    await context.persistDeviceStateRecord(
      nextBinding,
      syncState: _syncStateForZeppSync(
        sdkRowCount: sdkRowCount,
        healthRowCount: healthRowCount,
        healthHasHr: healthHasHr,
        sdkHasHr: sdkHasHr,
        healthConnectAttempted: healthConnectAttempted,
        healthResult: healthResult,
        sdkResult: sdkResult,
      ),
      sourceAdapterId: _sourceAdapterIdForZeppSync(
        sdkRowCount: sdkRowCount,
        healthRowCount: healthRowCount,
        healthConnectAttempted: healthConnectAttempted,
      ),
      statusText: combinedMessage,
    );
    await context.refreshLocalDatabaseState();

    final latestVital = context.readLatestVitalRecord();
    final nextWard = _selectedWard.copyWith(
      id: _currentWardStorageId,
      online: healthResult.isSuccess || sdkResult.isSuccess,
      lastPulse: latestVital != null && latestVital.pulse > 0
          ? latestVital.pulse
          : _selectedWard.lastPulse,
      spo2: latestVital != null && latestVital.spo2 > 0
          ? latestVital.spo2
          : _selectedWard.spo2,
      batteryPct: sdkResult.batteryPct ??
          healthResult.batteryPct ??
          currentBinding.batteryPct,
      syncAge: totalRowCount > 0
          ? hasHr
              ? 'только что'
              : 'есть метрики, HR нет'
          : 'ожидаем Zepp HR',
      locationAge: _selectedWard.locationAge,
      note: combinedMessage,
      pulseHistory: context.readPulseSeries().take(7).toList(growable: false),
    );
    context.replaceWard(nextWard);
    context.setWardSyncState(
      syncing: false,
      progress: totalRowCount > 0 ? 1 : 0,
      status: combinedMessage,
    );

    if (_prefsState.settings.notifyNewData && totalRowCount > 0) {
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'watch_new_data',
        marker: nextBinding.lastSyncAtIso,
        title: 'Watch Guard',
        body: combinedMessage,
        notificationId: 8804,
        minMinutes: 2,
      );
    }

    context.commit(
      totalRowCount > 0
          ? hasHr
              ? 'Zepp/Amazfit обновил HR. Сохранено $totalRowCount новых измерений.'
              : 'Zepp/Amazfit дал только частичные метрики без HR. Сохранено $totalRowCount строк, но задача пульса ещё не закрыта.'
          : combinedMessage,
      tone: hasHr && totalRowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<int> _persistZeppAppSdkMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: context.storageContext,
        wardId: _currentWardStorageId,
        deviceId: currentBinding.deviceId,
        result: result,
        sourceAdapterId: 'zepp_app_sdk',
        idPrefix: 'zepp-app-sdk-metric',
        nowIso: nowIso,
        initialPulse: _selectedWard.lastPulse,
        initialSpo2: _selectedWard.spo2,
        initialBattery: currentBinding.batteryPct,
      ),
    );
    final metricRows = await RuntimeDataCore.persistSupplementalMetrics(
      storageContext: context.storageContext,
      wardId: _currentWardStorageId,
      deviceId: currentBinding.deviceId,
      sourceAdapterId: 'zepp_app_sdk',
      result: result,
      idPrefix: 'zepp-app-sdk-metric',
      nowIso: nowIso,
    );
    runtimeLog(
      'health',
      'Zepp App SDK persistence: vitalRows=$vitalRows, metricRows=$metricRows, device=${_shortDeviceId(currentBinding.deviceId)}, sampledAt=${result.sampledAtIso.isEmpty ? 'none' : result.sampledAtIso}.',
    );
    return vitalRows + metricRows;
  }

  Future<int> _persistHaylouFitCloudSdkMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final vitalRows = await RuntimeDataCore.persistMetricSeries(
      MetricPersistenceOptions(
        storageContext: context.storageContext,
        wardId: _currentWardStorageId,
        deviceId: currentBinding.deviceId,
        result: result,
        sourceAdapterId: 'haylou_fitcloud_sdk',
        idPrefix: 'haylou-fitcloud-sdk-metric',
        nowIso: nowIso,
        initialPulse: _selectedWard.lastPulse,
        initialSpo2: _selectedWard.spo2,
        initialBattery: currentBinding.batteryPct,
        skipRowsWithoutData: true,
        allowBatteryOnlySampleRows: true,
        allowBatteryOnlySingleRow: true,
      ),
    );
    final metricRows = await _persistHaylouFitCloudSupplementalMetrics(
      currentBinding: currentBinding,
      result: result,
      nowIso: nowIso,
    );
    runtimeLog(
      'health',
      'Haylou FitCloud SDK persistence: vitalRows=$vitalRows, metricRows=$metricRows, device=${_shortDeviceId(currentBinding.deviceId)}, sampledAt=${result.sampledAtIso.isEmpty ? 'none' : result.sampledAtIso}.',
    );
    return vitalRows + metricRows;
  }

  Future<int> _persistHaylouFitCloudSupplementalMetrics({
    required DeviceBinding currentBinding,
    required DeviceMetricsResult result,
    required String nowIso,
  }) async {
    final samplesWithMetrics = result.samples
        .where(
          (sample) =>
              sample.steps != null ||
              sample.activeCaloriesKcal != null ||
              sample.totalCaloriesKcal != null,
        )
        .toList(growable: false);
    var insertedRows = 0;
    if (samplesWithMetrics.isNotEmpty) {
      for (var index = 0; index < samplesWithMetrics.length; index += 1) {
        final sample = samplesWithMetrics[index];
        final measuredAtIso =
            sample.sampledAtIso.isEmpty ? nowIso : sample.sampledAtIso;
        insertedRows += await _insertHaylouMetricIfPresent(
          id: 'haylou-fitcloud-sdk-step-$index',
          currentBinding: currentBinding,
          metricKey: 'steps',
          unit: 'steps',
          measuredAtIso: measuredAtIso,
          receivedAtIso: nowIso,
          value: sample.steps,
          sourcePackageName: sample.sourcePackageName,
          sourceLabel: sample.sourceLabel,
        );
        insertedRows += await _insertHaylouMetricIfPresent(
          id: 'haylou-fitcloud-sdk-active-calories-$index',
          currentBinding: currentBinding,
          metricKey: 'active_calories',
          unit: 'kcal',
          measuredAtIso: measuredAtIso,
          receivedAtIso: nowIso,
          value: sample.activeCaloriesKcal,
          sourcePackageName: sample.sourcePackageName,
          sourceLabel: sample.sourceLabel,
        );
        insertedRows += await _insertHaylouMetricIfPresent(
          id: 'haylou-fitcloud-sdk-total-calories-$index',
          currentBinding: currentBinding,
          metricKey: 'total_calories',
          unit: 'kcal',
          measuredAtIso: measuredAtIso,
          receivedAtIso: nowIso,
          value: sample.totalCaloriesKcal,
          sourcePackageName: sample.sourcePackageName,
          sourceLabel: sample.sourceLabel,
        );
      }
      return insertedRows;
    }

    insertedRows += await _insertHaylouMetricIfPresent(
      id: 'haylou-fitcloud-sdk-step-latest',
      currentBinding: currentBinding,
      metricKey: 'steps',
      unit: 'steps',
      measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
      receivedAtIso: nowIso,
      value: result.steps,
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
    );
    insertedRows += await _insertHaylouMetricIfPresent(
      id: 'haylou-fitcloud-sdk-active-calories-latest',
      currentBinding: currentBinding,
      metricKey: 'active_calories',
      unit: 'kcal',
      measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
      receivedAtIso: nowIso,
      value: result.activeCaloriesKcal,
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
    );
    insertedRows += await _insertHaylouMetricIfPresent(
      id: 'haylou-fitcloud-sdk-total-calories-latest',
      currentBinding: currentBinding,
      metricKey: 'total_calories',
      unit: 'kcal',
      measuredAtIso: result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
      receivedAtIso: nowIso,
      value: result.totalCaloriesKcal,
      sourcePackageName: result.sourcePackageName,
      sourceLabel: result.sourceLabel,
    );
    return insertedRows;
  }

  Future<int> _insertHaylouMetricIfPresent({
    required String id,
    required DeviceBinding currentBinding,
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
      context.storageContext,
      DeviceMetricRecord(
        id: '$id-${DateTime.now().toUtc().microsecondsSinceEpoch}',
        wardId: _currentWardStorageId,
        deviceId: currentBinding.deviceId,
        sourceAdapterId: 'haylou_fitcloud_sdk',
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

  Future<void> _refreshSelectedWardFromAndroidHealthOnly() async {
    if (!_prefsState.settings.healthConnectEnabled) {
      runtimeLog(
        'health',
        'Health-only sync skipped: Health Connect disabled by policy.',
      );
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
    runtimeLog(
      'health',
      'Health-only collector start: maxLookbackHours=24, expandLookback=true, healthConnectAvailable=${context.readHealthConnectAvailable()}.',
    );

    final result = await context.deviceScanService.collectSystemHealthMetrics(
      maxLookbackHours: 24,
      expandLookback: true,
    );
    runtimeLog(
      'health',
      'Health-only collector result: ${_metricsResultDebugLine(result)}',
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
    runtimeLog(
      'health',
      'Health-only persisted rows=$rowCount, syncState=${rowCount > 0 ? 'system_health_saved' : result.status.name}, sampledAt=${result.sampledAtIso}.',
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
          ? 'Health Connect обновлён. Сохранено $rowCount новых измерений.'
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
    runtimeLog(
      'health',
      'Health Connect persistence: vitalRows=$vitalRows, metricRows=$metricRows, device=${currentBinding.deviceId}, sampledAt=${result.sampledAtIso}.',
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

  bool _resultHasAnyMetrics(DeviceMetricsResult result) {
    return result.hasAnyMetrics ||
        result.samples.any((sample) => sample.hasAnyMetric);
  }

  String _latestSyncIsoFromResults(List<DeviceMetricsResult> results) {
    final samples = results
        .map((result) => result.sampledAtIso)
        .where((item) => item.trim().isNotEmpty)
        .toList(growable: false);
    if (samples.isEmpty) {
      return '';
    }
    samples.sort();
    return samples.last;
  }

  bool _resultHasHeartRate(DeviceMetricsResult result) {
    return (result.heartRate ?? 0) > 0 ||
        result.samples.any((sample) => (sample.heartRate ?? 0) > 0);
  }

  String _zeppHealthConnectSkippedMessage() {
    if (_currentPlatform != DebugPlatform.android) {
      return 'Health Connect для Zepp не запускался: текущая платформа не Android.';
    }
    if (!_prefsState.settings.healthConnectEnabled) {
      return 'Health Connect для Zepp отключён политикой сервера или локальными настройками.';
    }
    if (!context.readHealthConnectAvailable()) {
      return 'Health Connect для Zepp недоступен на этом Android-устройстве.';
    }
    return 'Health Connect для Zepp не запускался.';
  }

  DeviceMetricsResult _zeppHealthConnectMetricsOnly(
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
        : ' Для Zepp сохранены только samples источника Zepp/Amazfit.';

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

  bool _sampleMatchesZeppHealthSource(BleMetricSample sample) {
    return WatchDeviceRules.isZeppHealthSource(
      sourcePackageName: sample.sourcePackageName,
      sourceLabel: sample.sourceLabel,
      sampleSourceLabels: <String?>[sample.source],
    );
  }

  String _zeppHealthConnectRejectedMessage(DeviceMetricsResult result) {
    final source = _healthConnectSourceLabel(result);
    return 'Health Connect найден, но источник $source не относится к Zepp/Amazfit; данные не сохраняем под Zepp device.';
  }

  BleMetricSample? _latestSampleWith(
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

  String _latestSampleIso(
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

  String _sourceAdapterIdForZeppSync({
    required int sdkRowCount,
    required int healthRowCount,
    required bool healthConnectAttempted,
  }) {
    if (sdkRowCount > 0) {
      return 'zepp_app_sdk';
    }
    if (healthRowCount > 0 || healthConnectAttempted) {
      return 'android_health_layer';
    }
    return 'zepp_app_sdk';
  }

  String _syncStateForZeppSync({
    required int sdkRowCount,
    required int healthRowCount,
    required bool healthHasHr,
    required bool sdkHasHr,
    required bool healthConnectAttempted,
    required DeviceMetricsResult healthResult,
    required DeviceMetricsResult sdkResult,
  }) {
    if (sdkRowCount > 0) {
      return sdkHasHr ? 'zepp_app_sdk_hr_saved' : 'zepp_app_sdk_metrics_saved';
    }
    if (healthRowCount > 0) {
      return healthHasHr
          ? 'zepp_android_health_hr_saved'
          : 'zepp_android_health_partial_saved';
    }
    if (healthConnectAttempted &&
        sdkResult.status == DeviceMetricsStatus.unsupported) {
      return healthResult.isSuccess
          ? 'zepp_android_health_empty_sdk_unsupported'
          : 'zepp_multilayer_empty_sdk_unsupported';
    }
    if (healthConnectAttempted) {
      return healthResult.isSuccess
          ? 'zepp_android_health_empty'
          : 'zepp_android_health_failed';
    }
    return sdkResult.isSuccess ? 'zepp_app_sdk_empty' : 'zepp_app_sdk_failed';
  }

  String _zeppLayerSyncMessage({
    required DeviceMetricsResult healthResult,
    required DeviceMetricsResult sdkResult,
    required int healthRowCount,
    required int sdkRowCount,
    required bool healthConnectAttempted,
  }) {
    final parts = <String>[];
    final healthMessage = healthResult.message.trim();
    if (healthMessage.isNotEmpty) {
      parts.add('L1 Health Connect: $healthMessage');
    } else if (!healthConnectAttempted) {
      parts.add(_zeppHealthConnectSkippedMessage());
    }
    final sdkMessage = sdkResult.message.trim();
    if (sdkMessage.isNotEmpty) {
      parts.add('L2 Zepp SDK/API: $sdkMessage');
    }

    final totalRowCount = healthRowCount + sdkRowCount;
    if (totalRowCount > 0 &&
        !_resultHasHeartRate(healthResult) &&
        !_resultHasHeartRate(sdkResult)) {
      parts.add(
        'HR не получен: сохранены только частичные метрики, задача пульса остаётся открытой.',
      );
    }
    return parts.isEmpty
        ? 'Zepp/Amazfit layers завершили sync без новых данных.'
        : parts.join(' ');
  }

  String _sourceAdapterIdForHaylouSync({
    required int sdkRowCount,
    required int genericBleRowCount,
    required int healthRowCount,
  }) {
    if (sdkRowCount > 0) {
      return 'haylou_fitcloud_sdk';
    }
    if (genericBleRowCount > 0) {
      return 'android_ble_metrics';
    }
    if (healthRowCount > 0) {
      return 'android_health_layer';
    }
    return 'haylou_fitcloud_sdk';
  }

  String _syncStateForHaylouSync({
    required int sdkRowCount,
    required int genericBleRowCount,
    required int healthRowCount,
    required DeviceMetricsResult sdkResult,
    required DeviceMetricsResult genericBleResult,
    required DeviceMetricsResult healthResult,
  }) {
    if (sdkRowCount > 0) {
      return 'haylou_fitcloud_sdk_saved';
    }
    if (genericBleRowCount > 0) {
      return 'haylou_generic_ble_saved';
    }
    if (healthRowCount > 0) {
      return 'haylou_health_fallback_saved';
    }
    if (sdkResult.isSuccess) {
      return 'haylou_fitcloud_sdk_empty';
    }
    if (genericBleResult.isSuccess || healthResult.isSuccess) {
      return 'haylou_fallback_empty';
    }
    return 'haylou_fitcloud_sdk_failed';
  }

  String _haylouSavedMessage({
    required int sdkRowCount,
    required int genericBleRowCount,
    required int healthRowCount,
    required int totalRowCount,
  }) {
    if (sdkRowCount > 0) {
      return 'Haylou/FitCloud SDK обновил данные. Сохранено $totalRowCount новых измерений.';
    }
    if (genericBleRowCount > 0) {
      return 'Haylou generic BLE fallback обновил данные. Сохранено $totalRowCount новых измерений.';
    }
    if (healthRowCount > 0) {
      return 'Health Connect fallback Haylou обновил данные. Сохранено $totalRowCount новых измерений.';
    }
    return 'Haylou/FitCloud sync завершился без новых данных.';
  }

  bool _isHaylouHealthConnectFallbackAllowed(DeviceMetricsResult result) {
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

  String _haylouHealthConnectFallbackRejectedMessage(
    DeviceMetricsResult result,
  ) {
    final source = _healthConnectSourceLabel(result);
    return 'Health Connect fallback найден, но источник $source не относится к Haylou/FitCloud; данные не сохраняем под Haylou device.';
  }

  String _healthConnectSourceLabel(DeviceMetricsResult result) {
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

  String _haylouFitCloudSyncMessage({
    required DeviceMetricsResult sdkResult,
    required DeviceMetricsResult genericBleResult,
    required DeviceMetricsResult healthResult,
  }) {
    final parts = <String>[];
    if (sdkResult.message.trim().isNotEmpty) {
      parts.add('L2 SDK: ${sdkResult.message.trim()}');
    }
    if (genericBleResult.message.trim().isNotEmpty &&
        !genericBleResult.message.contains('skipped') &&
        !genericBleResult.message.contains('не запускался')) {
      parts.add('L2 generic: ${genericBleResult.message.trim()}');
    }
    if (healthResult.message.trim().isNotEmpty &&
        !healthResult.message.contains('skipped') &&
        !healthResult.message.contains('unavailable')) {
      parts.add('L1: ${healthResult.message.trim()}');
    }
    return parts.isEmpty
        ? 'Haylou/FitCloud SDK sync завершился без новых данных.'
        : parts.join(' ');
  }

  String _discoveredDeviceLabel(DiscoveredDevice device) {
    return 'name=${device.displayName}, id=${_shortDeviceId(device.deviceId)}, source=${device.source}';
  }

  String _scanDevicesSummary(DeviceScanResult result) {
    if (result.devices.isEmpty) {
      return 'found=none.';
    }
    return result.devices
        .take(4)
        .map(
          (device) =>
              '${device.displayName}/${_shortDeviceId(device.deviceId)} rssi=${device.rssi ?? 'n/a'} connected=${device.isConnected}',
        )
        .join('; ');
  }

  String _shortDeviceId(String value) {
    final trimmed = value.trim();
    if (trimmed.length <= 8) {
      return trimmed.isEmpty ? 'none' : trimmed;
    }
    return '...${trimmed.substring(trimmed.length - 6)}';
  }

  String _missingPermissionsLabel(List<String> permissions) {
    return permissions.isEmpty ? 'none' : permissions.join(', ');
  }

  String _metricsResultDebugLine(DeviceMetricsResult result) {
    final source = result.sourceLabel?.trim().isNotEmpty == true
        ? result.sourceLabel!.trim()
        : result.sourcePackageName?.trim().isNotEmpty == true
            ? result.sourcePackageName!.trim()
            : 'unknown';
    final missing = result.missingPermissions.isEmpty
        ? 'none'
        : result.missingPermissions.join(', ');
    return 'status=${result.status.name}, success=${result.isSuccess}, sampledAt=${result.sampledAtIso.isEmpty ? 'none' : result.sampledAtIso}, source=$source, samples=${result.samples.length}, pulse=${result.heartRate ?? 'none'}, spo2=${result.spo2 ?? 'none'}, steps=${result.steps ?? 'none'}, activeCalories=${result.activeCaloriesKcal ?? 'none'}, totalCalories=${result.totalCaloriesKcal ?? 'none'}, missing=$missing, message=${result.message}';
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

    if (WatchDeviceRules.isXiaomiCompanionIdentity(
      watchModel: binding.watchModel,
      bluetoothName: binding.bluetoothName,
      companionApp: binding.companionApp,
    )) {
      if (!context.readHealthConnectAvailable()) {
        return 'Mi Fit / Mi Fitness показал sync, но Health Connect на этом Android не найден. Для Xiaomi/Redmi без Health Connect данные будут собираться плохо или не придут в приложение.';
      }
      return 'Mi Fit / Mi Fitness показал sync, но Health Connect ещё не дал нашему приложению пригодных записей. Проверь доступ к Heart Rate, Oxygen и Steps для Watch Guard.';
    }
    if (WatchDeviceRules.isHaylouFitCloudIdentity(
      watchModel: binding.watchModel,
      bluetoothName: binding.bluetoothName,
      companionApp: binding.companionApp,
    )) {
      if (!context.readHealthConnectAvailable()) {
        return 'Haylou Fun хранит данные часов у себя, но Health Connect на этом Android не найден. Для L1-сбора Haylou нужен системный Health Connect export.';
      }
      return 'Haylou Fun пока не дал пригодных записей в Health Connect. Открой Haylou Fun -> third-party sync / Sync to Health Connect, выдай write-доступы и обнови данные часов.';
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
