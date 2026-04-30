part of 'watch_layer.dart';

class _WatchAutoCheckFlow {
  const _WatchAutoCheckFlow(this.runtime);

  final _WatchLayerRuntime runtime;

  WatchLayerContext get context => runtime.context;

  Future<void> run() async {
    if (context.readIsSyncingWard()) {
      runtimeLog(
        'watch',
        'Auto-check skipped because another watch sync is already running.',
      );
      return;
    }

    final devices = context
        .readConnectedDevices()
        .where((device) => !device.isTestDevice)
        .toList(growable: false);
    if (devices.isEmpty) {
      runtimeLog(
        'watch',
        'Auto-check start: no saved watch devices, running nearby scan.',
      );
      final scan = await context.deviceScanService.scanNearbyDevices();
      final candidates = scan.devices
          .where(
            (device) => WatchDeviceRules.shouldAutoAddScannedDevice(
              device,
              knownWatchModel:
                  context.deviceLab.watchByModel(device.name) != null,
            ),
          )
          .take(3)
          .toList(growable: false);
      runtimeLog(
        'watch',
        'Auto-check scan result: status=${scan.status.name}, devices=${scan.devices.length}, autoCandidates=${candidates.length}.',
      );
      if (candidates.isEmpty) {
        context.setFlash(
          FlashMessage(
            tone: FlashTone.info,
            text: scan.devices.isEmpty
                ? scan.message
                : 'Найдено ${scan.devices.length} BLE-устройств. Откройте "Добавить / сканировать" и выберите часы вручную.',
          ),
        );
        return;
      }
      for (final candidate in candidates) {
        await runtime.addScannedDevice(candidate);
      }
    }

    final devicesToCheck = context
        .readConnectedDevices()
        .where((device) => !device.isTestDevice)
        .toList(growable: false);
    if (devicesToCheck.isEmpty) {
      return;
    }

    context.setWardSyncState(
      syncing: true,
      progress: 0.04,
      status: 'Автопроверка watch-слоёв...',
    );

    for (var index = 0; index < devicesToCheck.length; index += 1) {
      final device = devicesToCheck[index];
      final baseProgress = 0.08 + (index / devicesToCheck.length) * 0.72;
      context.setWardSyncState(
        syncing: true,
        progress: baseProgress.clamp(0.04, 0.84),
        status: 'Проверяем ${device.watchModel}...',
      );
      runtimeLog(
        'watch',
        'Auto-check device start: device=${runtime._shortDeviceId(device.deviceId)}, adapter=${device.adapterId}, model=${device.watchModel}.',
      );
      context.applyConnectedDevice(device, shouldNotify: true);
      await runtime.refreshActiveDeviceRuntimeState();

      final current = runtime._activeDevice ?? device;
      if (runtime._currentPlatform == DebugPlatform.android &&
          current.adapterId != 'health_layer' &&
          current.adapterId != 'zepp_app_sdk' &&
          !current.isConnected) {
        await runtime.pairActiveDevice();
      }

      final afterPair = runtime._activeDevice ?? current;
      if (runtime._currentPlatform == DebugPlatform.android &&
          (afterPair.adapterId == 'vendor_sdk' ||
              WatchDeviceRules.shouldUseHaylouFitCloudSdk(afterPair)) &&
          !afterPair.hasGattInventory) {
        await runtime.openActiveBleSession();
      }

      await runtime.refreshSelectedWard(allowWhileSyncing: true);
    }

    context.setWardSyncState(
      syncing: false,
      progress: 1,
      status: 'Автопроверка watch-слоёв завершена.',
    );
    context.commit('Автопроверка watch-слоёв завершена.');
  }
}
