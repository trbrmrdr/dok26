part of 'app_controller.dart';

extension AppControllerDevices on AppController {
  Future<void> addTestDeviceForDebug() async {
    if (!kDebugMode) {
      return;
    }

    final watch = _deviceLab.debugTestWatchForPlatform(currentPlatform);
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final binding = DeviceBinding(
      deviceId: 'test-${DateTime.now().millisecondsSinceEpoch}',
      adapterId: watch.recommendedAdapterId,
      adapterLabel: ConnectorRegistry.byId(watch.recommendedAdapterId).label,
      layerLabel: ConnectorRegistry.byId(watch.recommendedAdapterId).layer ==
              ConnectorLayer.healthLayer
          ? 'L1 · Health layer'
          : ConnectorRegistry.byId(watch.recommendedAdapterId).layer ==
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
    _commit('Тестовое устройство добавлено в runtime только для debug.');
  }

  Future<void> addScannedDevice(DiscoveredDevice device) async {
    final known = _deviceLab.watchByModel(device.name);
    final adapterId = known?.recommendedAdapterId ?? 'vendor_sdk';
    final adapter = ConnectorRegistry.byId(adapterId);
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
    await _persistDeviceStateRecord(
      binding,
      syncState: 'device_added',
      statusText: binding.statusText,
    );
    await _refreshLocalDatabaseState();
    _commit('Реальное устройство ${binding.watchModel} добавлено.');
  }

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) async {
    final result = await _deviceScanService.pairBleDevice(device.address);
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
    await _persistDeviceStateRecord(
      nextBinding,
      syncState: 'runtime_probe',
      statusText: nextBinding.statusText,
    );
    await _refreshLocalDatabaseState();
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
      _applyConnectedDevice(nextBinding);
      await _persistDeviceStateRecord(
        nextBinding,
        syncState: result.isSuccess ? 'paired' : 'pair_checked',
        statusText: nextBinding.statusText,
      );
      await _refreshLocalDatabaseState();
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
  }

  Future<void> openActiveBleSession() async {
    final current = activeDevice;
    if (current == null ||
        current.isTestDevice ||
        current.deviceId.trim().isEmpty) {
      return;
    }

    final result = await _deviceScanService.openBleSession(current.deviceId);
    if (result.isSuccess) {
      final probedDevice = result.device;
      final nextBinding = current.copyWith(
        isConnected: probedDevice?.isConnected ?? current.isConnected,
        bluetoothName: (probedDevice?.name.trim().isNotEmpty ?? false)
            ? probedDevice!.name.trim()
            : current.bluetoothName,
        statusText: _statusTextForSession(current.watchModel, result),
        lastBleSessionAtIso: DateTime.now().toUtc().toIso8601String(),
        gattServices:
            result.services.map(_mapGattServiceInfoToBinding).toList(growable: false),
      );
      _applyConnectedDevice(nextBinding);
      await _persistDeviceStateRecord(
        nextBinding,
        syncState: 'gatt_inventory_ready',
        statusText: nextBinding.statusText,
      );
      await _refreshLocalDatabaseState();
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
  }

  Future<DeviceScanResult> startDeviceScan() async {
    final result = await _deviceScanService.scanNearbyDevices();
    setFlash(
      FlashMessage(
        tone:
            result.status == DeviceScanStatus.ok ? FlashTone.success : FlashTone.info,
        text: result.message,
      ),
    );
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
    setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки Bluetooth открыты.',
      ),
    );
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

    final adapter = ConnectorRegistry.byId(currentBinding.adapterId);

    if (!currentBinding.isTestDevice &&
        currentPlatform == DebugPlatform.android &&
        (currentBinding.adapterId == 'vendor_sdk' ||
            currentBinding.adapterId == 'health_layer')) {
      await _refreshSelectedWardFromAndroidCollectors(currentBinding);
      return;
    }

    if (!currentBinding.isTestDevice && !adapter.productionReady) {
      if (prefsState.settings.notifyManualSyncNeeded) {
        final marker = '${currentBinding.deviceId}:${currentBinding.adapterId}';
        final canNotify = await AppPrefsStore.shouldNotifyEvent(
          'manual_sync_needed',
          marker: marker,
          minMinutes: 15,
        );
        if (canNotify) {
          final shown = await _platformBridgeService.showLocalNotification(
            title: 'Watch Guard',
            body:
                'Для ${currentBinding.watchModel} живой sync-коннектор ещё не подключён. Нужен рабочий vendor/health adapter.',
            notificationId: 8803,
          );
          if (shown) {
            await AppPrefsStore.markEventNotified(
              'manual_sync_needed',
              marker: marker,
            );
          }
        }
      }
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

    await Future<void>.delayed(const Duration(milliseconds: 120));
    _setWardSyncState(
      syncing: true,
      progress: 0.68,
      status: 'Сохраняем локальный snapshot без сервера...',
    );
    final payload = await adapter.fetchLatest(selectedWard);
    final nextWard = selectedWard.copyWith(
      id: currentWardStorageId,
      online: true,
      lastPulse: payload.lastPulse,
      spo2: payload.spo2,
      batteryPct: payload.batteryPct,
      syncAge: payload.sampleAge,
      locationAge: payload.locationAge,
      note: payload.note,
      pulseHistory: <int>[
        ...selectedWard.pulseHistory.skip(1),
        payload.lastPulse,
      ],
    );
    final nextBinding = currentBinding.copyWith(
      batteryPct: nextWard.batteryPct,
      lastSyncAtIso: DateTime.now().toUtc().toIso8601String(),
    );
    _applyConnectedDevice(nextBinding, shouldNotify: false);
    final vitalRecord = DeviceVitalRecord(
      id: 'vital-${DateTime.now().microsecondsSinceEpoch}',
      wardId: currentWardStorageId,
      deviceId: nextBinding.deviceId,
      sourceAdapterId: nextBinding.adapterId,
      measuredAtIso: DateTime.now().toUtc().toIso8601String(),
      receivedAtIso: DateTime.now().toUtc().toIso8601String(),
      pulse: nextWard.lastPulse,
      spo2: nextWard.spo2,
      batteryPct: nextWard.batteryPct,
      uploadState: 'queued',
    );
    await _localDatabase.insertVital(vitalRecord);
    await _persistDeviceStateRecord(
      nextBinding,
      syncState: 'local_sync_saved',
      statusText: payload.note,
    );
    await _refreshLocalDatabaseState();
    _replaceWard(nextWard);
    _setWardSyncState(
      syncing: true,
      progress: 1,
      status: 'Последнее обновление: ${nextWard.syncAge}.',
    );
    await Future<void>.delayed(const Duration(milliseconds: 180));
    _setWardSyncState(
      syncing: false,
      progress: 1,
      status: 'Последнее обновление: ${nextWard.syncAge}.',
    );
    if (prefsState.settings.notifyNewData) {
      final marker = nextBinding.lastSyncAtIso;
      final canNotify = await AppPrefsStore.shouldNotifyEvent(
        'watch_new_data',
        marker: marker,
        minMinutes: 2,
      );
      if (canNotify) {
        final shown = await _platformBridgeService.showLocalNotification(
          title: 'Watch Guard',
          body:
              'Локальный sync завершён: pulse ${nextWard.lastPulse}, SpO2 ${nextWard.spo2}, battery ${nextWard.batteryPct}%.',
          notificationId: 8804,
        );
        if (shown) {
          await AppPrefsStore.markEventNotified(
            'watch_new_data',
            marker: marker,
          );
        }
      }
    }
    _commit('Синхронизация завершена.');
  }

  Future<void> _refreshSelectedWardFromAndroidCollectors(
    DeviceBinding currentBinding,
  ) async {
    _setWardSyncState(
      syncing: true,
      progress: 0.12,
      status: 'Запускаем Android L1 + L2 collectors...',
    );
    final results = await Future.wait<DeviceMetricsResult>(<Future<DeviceMetricsResult>>[
      _deviceScanService.collectSystemHealthMetrics(),
      _deviceScanService.collectBleMetrics(currentBinding.deviceId),
    ]);
    final l1Result = results[0];
    final l2Result = results[1];
    final combinedMessage = _combinedCollectorStatusText(l1Result, l2Result);
    final latestSyncIso = _latestSyncIsoFromResults(l1Result, l2Result);

    final nextBinding = currentBinding.copyWith(
      isConnected: l2Result.device?.isConnected ?? currentBinding.isConnected,
      bluetoothName: l2Result.device?.name.trim().isNotEmpty == true
          ? l2Result.device!.name.trim()
          : currentBinding.bluetoothName,
      batteryPct: l2Result.batteryPct ?? currentBinding.batteryPct,
      statusText: combinedMessage,
      lastSyncAtIso: latestSyncIso.isEmpty
          ? DateTime.now().toUtc().toIso8601String()
          : latestSyncIso,
      gattServices: l2Result.services
          .map(
            (service) => DeviceGattService(
              uuid: service.uuid,
              isPrimary: service.isPrimary,
              characteristics: service.characteristics
                  .map(
                    (item) => DeviceGattCharacteristic(
                      uuid: item.uuid,
                      propertiesLabel: item.propertiesLabel,
                    ),
                  )
                  .toList(growable: false),
            ),
          )
          .toList(growable: false),
    );
    _applyConnectedDevice(nextBinding, shouldNotify: false);
    final l1RowCount = await _persistAndroidSystemHealthMetrics(
      currentBinding,
      l1Result,
    );
    final l2RowCount = await _persistAndroidBleMetrics(
      currentBinding,
      l2Result,
    );
    final totalRowCount = l1RowCount + l2RowCount;
    await _persistDeviceStateRecord(
      nextBinding,
      syncState: totalRowCount > 0
          ? 'collectors_saved'
          : (l1Result.isSuccess || l2Result.isSuccess)
              ? 'collectors_partial'
              : 'collectors_empty',
      sourceAdapterId: totalRowCount > 0
          ? 'android_collectors'
          : (l2Result.hasAnyMetrics ? 'android_ble_metrics' : 'android_health_layer'),
      statusText: combinedMessage,
    );

    if (!l1Result.isSuccess && !l2Result.isSuccess) {
      await _refreshLocalDatabaseState();
      _setWardSyncState(
        syncing: false,
        progress: 0,
        status: combinedMessage,
      );
      _commit(
        combinedMessage,
        tone: FlashTone.info,
      );
      return;
    }
    await _refreshLocalDatabaseState();

    final latestVital = latestVitalRecord;
    final nextWard = selectedWard.copyWith(
      id: currentWardStorageId,
      online: true,
      lastPulse: latestVital?.pulse ?? selectedWard.lastPulse,
      spo2: latestVital?.spo2 ?? selectedWard.spo2,
      batteryPct: l2Result.batteryPct ?? currentBinding.batteryPct,
      syncAge: totalRowCount > 0 ? 'только что' : 'частичный sync',
      locationAge: selectedWard.locationAge,
      note: combinedMessage,
      pulseHistory: pulseSeriesForSelectedWard().take(7).toList(growable: false),
    );
    _replaceWard(nextWard);
    _setWardSyncState(
      syncing: false,
      progress: 1,
      status: combinedMessage,
    );

    if (prefsState.settings.notifyNewData &&
        totalRowCount > 0) {
      final marker = nextBinding.lastSyncAtIso;
      final canNotify = await AppPrefsStore.shouldNotifyEvent(
        'watch_new_data',
        marker: marker,
        minMinutes: 2,
      );
      if (canNotify) {
        final shown = await _platformBridgeService.showLocalNotification(
          title: 'Watch Guard',
          body: combinedMessage,
          notificationId: 8804,
        );
        if (shown) {
          await AppPrefsStore.markEventNotified(
            'watch_new_data',
            marker: marker,
          );
        }
      }
    }

    _commit(
      totalRowCount > 0
          ? 'Синхронизация завершена через Android collectors. Сохранено $totalRowCount живых sample-записей.'
          : combinedMessage,
      tone: totalRowCount > 0 ? FlashTone.success : FlashTone.info,
    );
  }

  Future<int> _persistAndroidSystemHealthMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final systemSamples =
        result.samples.where((sample) => sample.hasAnyMetric).toList(growable: false);
    if (systemSamples.isEmpty && result.heartRate == null && result.spo2 == null) {
      return 0;
    }

    var insertedRows = 0;
    if (systemSamples.isNotEmpty) {
      var rollingPulse = selectedWard.lastPulse;
      var rollingSpo2 = selectedWard.spo2;
      for (var index = 0; index < systemSamples.length; index += 1) {
        final sample = systemSamples[index];
        rollingPulse = sample.heartRate ?? rollingPulse;
        rollingSpo2 = sample.spo2 ?? rollingSpo2;
        await _localDatabase.insertVital(
          DeviceVitalRecord(
            id:
                'system-metric-${DateTime.now().microsecondsSinceEpoch}-$index-${sample.source}',
            wardId: currentWardStorageId,
            deviceId: currentBinding.deviceId,
            sourceAdapterId: 'android_health_layer',
            measuredAtIso: sample.sampledAtIso.isEmpty
                ? DateTime.now().toUtc().toIso8601String()
                : sample.sampledAtIso,
            receivedAtIso: DateTime.now().toUtc().toIso8601String(),
            pulse: rollingPulse,
            spo2: rollingSpo2,
            batteryPct: currentBinding.batteryPct,
            uploadState: 'queued',
          ),
        );
        insertedRows += 1;
      }
      return insertedRows;
    }

    await _localDatabase.insertVital(
      DeviceVitalRecord(
        id: 'system-metric-${DateTime.now().microsecondsSinceEpoch}',
        wardId: currentWardStorageId,
        deviceId: currentBinding.deviceId,
        sourceAdapterId: 'android_health_layer',
        measuredAtIso: result.sampledAtIso.isEmpty
            ? DateTime.now().toUtc().toIso8601String()
            : result.sampledAtIso,
        receivedAtIso: DateTime.now().toUtc().toIso8601String(),
        pulse: result.heartRate ?? selectedWard.lastPulse,
        spo2: result.spo2 ?? selectedWard.spo2,
        batteryPct: currentBinding.batteryPct,
        uploadState: 'queued',
      ),
    );
    return 1;
  }

  Future<int> _persistAndroidBleMetrics(
    DeviceBinding currentBinding,
    DeviceMetricsResult result,
  ) async {
    final existingVital = _recentVitalRecords
        .where((item) => item.deviceId == currentBinding.deviceId)
        .cast<DeviceVitalRecord?>()
        .firstOrNull;
    final bleSamples =
        result.samples.where((sample) => sample.hasAnyMetric).toList(growable: false);
    final resolvedPulse = result.heartRate;
    final resolvedSpo2 = result.spo2;
    final fallbackPulse =
        resolvedPulse ?? existingVital?.pulse ?? selectedWard.lastPulse;
    final fallbackSpo2 = resolvedSpo2 ?? existingVital?.spo2 ?? selectedWard.spo2;
    final canPersistVital =
        bleSamples.isNotEmpty || resolvedPulse != null || resolvedSpo2 != null;
    if (!canPersistVital) {
      return 0;
    }

    var insertedRows = 0;
    if (bleSamples.isNotEmpty) {
      var rollingPulse = existingVital?.pulse ?? selectedWard.lastPulse;
      var rollingSpo2 = existingVital?.spo2 ?? selectedWard.spo2;
      var rollingBattery = currentBinding.batteryPct;
      for (var index = 0; index < bleSamples.length; index += 1) {
        final sample = bleSamples[index];
        rollingPulse = sample.heartRate ?? rollingPulse;
        rollingSpo2 = sample.spo2 ?? rollingSpo2;
        rollingBattery = sample.batteryPct ?? rollingBattery;
        await _localDatabase.insertVital(
          DeviceVitalRecord(
            id:
                'ble-metric-${DateTime.now().microsecondsSinceEpoch}-$index-${sample.source}',
            wardId: currentWardStorageId,
            deviceId: currentBinding.deviceId,
            sourceAdapterId: 'android_ble_metrics',
            measuredAtIso: sample.sampledAtIso.isEmpty
                ? DateTime.now().toUtc().toIso8601String()
                : sample.sampledAtIso,
            receivedAtIso: DateTime.now().toUtc().toIso8601String(),
            pulse: rollingPulse,
            spo2: rollingSpo2,
            batteryPct: rollingBattery,
            uploadState: 'queued',
          ),
        );
        insertedRows += 1;
      }
      return insertedRows;
    }

    await _localDatabase.insertVital(
      DeviceVitalRecord(
        id: 'ble-metric-${DateTime.now().microsecondsSinceEpoch}',
        wardId: currentWardStorageId,
        deviceId: currentBinding.deviceId,
        sourceAdapterId: 'android_ble_metrics',
        measuredAtIso: result.sampledAtIso.isEmpty
            ? DateTime.now().toUtc().toIso8601String()
            : result.sampledAtIso,
        receivedAtIso: DateTime.now().toUtc().toIso8601String(),
        pulse: fallbackPulse,
        spo2: fallbackSpo2,
        batteryPct: result.batteryPct ?? currentBinding.batteryPct,
        uploadState: 'queued',
      ),
    );
    return 1;
  }

  String _combinedCollectorStatusText(
    DeviceMetricsResult l1Result,
    DeviceMetricsResult l2Result,
  ) {
    final parts = <String>[];
    if (l1Result.message.trim().isNotEmpty) {
      parts.add('L1: ${l1Result.message.trim()}');
    }
    if (l2Result.message.trim().isNotEmpty) {
      parts.add('L2: ${l2Result.message.trim()}');
    }
    return parts.isEmpty ? 'Android collectors завершили sync.' : parts.join(' ');
  }

  String _latestSyncIsoFromResults(
    DeviceMetricsResult l1Result,
    DeviceMetricsResult l2Result,
  ) {
    final samples = <String>[
      l1Result.sampledAtIso,
      l2Result.sampledAtIso,
    ].where((item) => item.trim().isNotEmpty).toList(growable: false);
    if (samples.isEmpty) {
      return '';
    }
    samples.sort();
    return samples.last;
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
}
