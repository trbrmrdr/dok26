part of 'app_controller.dart';

extension AppControllerRuntime on AppController {
  String get currentFreshnessTarget =>
      knownWatchProfile?.freshnessTarget ?? _fallbackFreshnessTarget();

  List<String> get currentSyncNowSteps =>
      knownWatchProfile?.syncNowSteps ?? _fallbackSyncSteps();

  List<String> get currentTroubleshooting =>
      knownWatchProfile?.troubleshooting ?? _fallbackTroubleshooting();

  List<String> get currentFreshnessChecks =>
      knownWatchProfile?.freshnessChecks ?? _fallbackFreshnessChecks();

  Future<void> initializeLocalRuntime() async {
    await ensureBackgroundRuntimeImpl(reason: 'bootstrap');
    await refreshSystemPermissionStateImpl(notify: false);
    await refreshLocalDatabaseStateImpl();
    restartGpsPolicyLoopImpl();
    await restoreAfterBootIfNeeded();
    await tryAutoRefreshAfterResume();
    await persistStateImpl();
  }

  Future<void> enableDemoMode() async {
    _prefsState = prefsState.copyWith(
      settings: prefsState.settings.copyWith(allowDemoData: true),
    );
    if (uiSummary.wards.isEmpty) {
      addDemoWard();
      return;
    }
    commitStateImpl('Демо-данные включены только по ручному запросу.');
  }

  Future<void> disableDemoMode() async {
    _prefsState = prefsState.copyWith(
      settings: prefsState.settings.copyWith(allowDemoData: false),
    );
    final realWardPresent = uiSummary.wards.any(
      (ward) => ward.name != Ward.placeholder().name,
    );
    if (!realWardPresent && !hasPersistedVitals && !hasPersistedLocations) {
      _uiSummary = UiSummaryState.seed();
    }
    await refreshLocalDatabaseStateImpl();
    commitStateImpl('Демо-данные отключены.');
  }

  void selectWard(String wardId) {
    _uiSummary = uiSummary.copyWith(selectedWardId: wardId);
    _notify();
    unawaited(refreshLocalDatabaseStateImpl());
    unawaited(persistStateImpl());
  }

  void selectAdapter(String adapterId) {
    _deviceRuntime = deviceRuntime.copyWith(selectedAdapterId: adapterId);
    commitStateImpl('Слой подключения переключён.');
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

    _deviceRuntime = deviceRuntime.copyWith(
      activeDeviceId: nextBinding.deviceId,
      deviceBinding: nextBinding,
      selectedAdapterId: nextBinding.adapterId,
    );
    _prefsState = prefsState.copyWith(
      controlForm: prefsState.controlForm.copyWith(
        watchModel: nextBinding.watchModel,
        sourceType: nextBinding.adapterId,
      ),
    );
    _notify();
    unawaited(refreshLocalDatabaseStateImpl());
    unawaited(persistStateImpl());
    setFlash(
      FlashMessage(
        tone: FlashTone.success,
        text: 'Активное устройство переключено на ${nextBinding.watchModel}.',
      ),
    );
  }

  void togglePermissionGrant(String permissionId) {
    unawaited(handlePermissionActionImpl(permissionId));
  }

  Future<void> captureCurrentLocation() => captureCurrentLocationImpl();

  Future<void> triggerSos() async {
    final ward = selectedWard;
    final alert = WardAlert(
      id: 'alert-sos-${DateTime.now().millisecondsSinceEpoch}',
      title: 'SOS сигнал сформирован',
      message:
          'Локально сохранён тревожный пакет: ${ward.lastPulse} bpm, battery ${ward.batteryPct}%, ${ward.locationLabel}.',
      severity: AlertSeverity.critical,
      status: AlertState.newAlert,
      triggeredAt: 'сейчас',
    );
    replaceWardImpl(
      ward.copyWith(
        online: true,
        syncAge: 'только что',
        alerts: <WardAlert>[alert, ...ward.alerts],
      ),
    );
    if (prefsState.settings.notifyNewData) {
      await _platformBridgeService.showLocalNotification(
        title: 'Watch Guard',
        body:
            'Сформирован локальный SOS пакет: pulse ${ward.lastPulse}, battery ${ward.batteryPct}%.',
        notificationId: 8807,
      );
    }
    commitStateImpl('Локальный SOS пакет сформирован.', tone: FlashTone.danger);
  }

  void acknowledgeAlert([String? alertId]) {
    final ward = selectedWard;
    final alerts = <WardAlert>[];
    for (var index = 0; index < ward.alerts.length; index += 1) {
      final current = ward.alerts[index];
      if ((alertId != null && current.id == alertId) ||
          (alertId == null && index == 0)) {
        alerts.add(current.copyWith(status: AlertState.acked));
      } else {
        alerts.add(current);
      }
    }
    replaceWardImpl(ward.copyWith(alerts: alerts));
    commitStateImpl('Тревога подтверждена.');
  }

  void addDemoWard() {
    final nextId = 'ward-${DateTime.now().millisecondsSinceEpoch}';
    final nextWard = Ward(
      id: nextId,
      name: 'Демо-профиль',
      age: 0,
      relation: 'demo',
      locationLabel: 'Демо-точка',
      locationAge: 'только что',
      online: true,
      lastPulse: 82,
      spo2: 97,
      batteryPct: 76,
      syncAge: 'только что',
      note: 'Демо-данные показаны только по явному запросу.',
      diagnosis: '',
      medicines: '',
      allergies: '',
      doctor: '',
      doctorPhone: '',
      emergencyNote: '',
      permissions: const WardPermissions(
        vitals: true,
        location: true,
        alerts: true,
      ),
      pulseHistory: const <int>[80, 82, 83, 81, 82, 84, 82],
      alerts: const <WardAlert>[],
    );
    _uiSummary = uiSummary.copyWith(
      wards: <Ward>[nextWard, ...uiSummary.wards],
      selectedWardId: nextId,
    );
    commitStateImpl('Демо-профиль добавлен вручную.');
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
    replaceWardImpl(ward.copyWith(permissions: nextPermissions));
    commitStateImpl('Права доступа обновлены.');
  }

  Future<void> clearLocalStoredData() async {
    await _localDatabase.clearAll();
    _recentVitalRecords = const <DeviceVitalRecord>[];
    _recentLocationRecords = const <DeviceLocationRecord>[];
    _recentDeviceStateRecords = const <DeviceStateRecord>[];
    _localDatabaseSummary = LocalDatabaseSummary.empty();
    if (!isDemoModeEnabled) {
      _uiSummary = UiSummaryState.seed();
    }
    await persistStateImpl();
    _notify();
    setFlash(
      const FlashMessage(
        tone: FlashTone.success,
        text: 'Локальная SQLite-база очищена.',
      ),
    );
  }

  void nudgeSelectedWard() {
    if (!isDemoModeEnabled) {
      commitStateImpl(
        'Preview доступен только после ручного включения демо-режима.',
        tone: FlashTone.info,
      );
      return;
    }
    final ward = selectedWard;
    final random = Random();
    final nextPulse = max(60, ward.lastPulse + (random.nextBool() ? 2 : -2));
    replaceWardImpl(
      ward.copyWith(
        lastPulse: nextPulse,
        syncAge: 'сейчас',
        locationAge: '1 мин назад',
        batteryPct: max(12, ward.batteryPct - 1),
        pulseHistory: <int>[...ward.pulseHistory.skip(1), nextPulse],
      ),
    );
    commitStateImpl('Локальный preview обновлён.');
  }

  Future<void> refreshSystemPermissionStateImpl({bool notify = true}) async {
    final runtime = await _platformBridgeService.inspectRuntime();
    final locationAccess = await _locationCaptureService.inspectAccess();

    _platformRuntime = runtime;
    _locationAccess = locationAccess;

    final nextPermissionGrants = <String, bool>{
      ..._deviceLab.defaultPermissionGrants,
      ...deviceRuntime.permissionGrants,
      'android.bluetooth': runtime.bluetoothPermissionGranted,
      'android.body_sensors': runtime.bodySensorsPermissionGranted,
      'android.notifications': runtime.notificationPermissionGranted,
      'android.location': locationAccess.permissionGranted,
      'android.background_location': locationAccess.backgroundGranted,
    };

    _deviceRuntime = deviceRuntime.copyWith(
      permissionGrants: nextPermissionGrants,
    );

    if (notify) {
      _notify();
    }
    await persistStateImpl();
  }

  Future<void> onAppLifecycleChangedImpl(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      await ensureBackgroundRuntimeImpl(reason: 'resume');
      await refreshSystemPermissionStateImpl();
      restartGpsPolicyLoopImpl();
      await tryAutoRefreshAfterResume();
      return;
    }

    if (state == AppLifecycleState.detached) {
      _gpsPolicyService.stop();
    }
  }

  Future<void> restoreAfterBootIfNeeded() async {
    final signal = await _platformBridgeService.consumeBootRecoverySignal();
    if (!signal.pending) {
      return;
    }

    final bootLabel = signal.hasTimestamp
        ? formatTimestampLabelImpl(signal.bootAtIso)
        : 'только что';

    if (prefsState.settings.notifyAppRestartedDev) {
      await _notifyEventIfAllowed(
        key: 'boot_recovery',
        marker: signal.bootAtIso,
        title: 'Watch Guard',
        body:
            'Телефон перезагрузился. Приложение восстановило локальный runtime и проверяет GPS/runtime policy.',
        notificationId: 8802,
      );
    }

    await refreshActiveDeviceRuntimeState();
    await ensureBackgroundRuntimeImpl(reason: 'boot_recovery');

    if (headlessRuntimeOwnsCollection) {
      await refreshLocalDatabaseStateImpl();
      setFlash(
        FlashMessage(
          tone: FlashTone.success,
          text:
              'После ребута headless runtime уже активен и сам продолжает GPS/BLE сбор, boot: $bootLabel.',
        ),
      );
      return;
    }

    final access = await _locationCaptureService.inspectAccess();
    if (!access.serviceEnabled || !access.permissionGranted) {
      setFlash(
        const FlashMessage(
          tone: FlashTone.info,
          text:
              'После ребута runtime восстановлен, но GPS пока не активен: проверь геолокацию и системные сервисы.',
        ),
      );
      return;
    }

    await _gpsPolicyService.triggerNow(
      settings: prefsState.settings,
      onTick: runGpsPolicyTickImpl,
    );
    await tryAutoRefreshAfterResume(force: true);
    setFlash(
      FlashMessage(
        tone: FlashTone.success,
        text:
            'После ребута локальный runtime восстановлен. GPS policy снова запущен, boot: $bootLabel.',
      ),
    );
  }

  Future<void> ensureBackgroundRuntimeImpl({
    required String reason,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return;
    }
    _platformRuntime = await _platformBridgeService.startBackgroundRuntime(
      reason: reason,
    );
  }

  Future<void> tryAutoRefreshAfterResume({bool force = false}) async {
    if (headlessRuntimeOwnsCollection) {
      return;
    }
    final current = activeDevice;
    if (kIsWeb || current == null || current.isTestDevice) {
      return;
    }

    if (!isBluetoothEnabled) {
      return;
    }

    final latestIso =
        latestDeviceStateRecord?.recordedAtIso ?? current.lastSyncAtIso;
    if (!force && !_isRefreshStale(latestIso)) {
      return;
    }

    await refreshSelectedWard();
  }

  bool _isRefreshStale(String? isoString) {
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    final diff = DateTime.now().toUtc().difference(parsed);
    return diff.inMinutes >= max(1, prefsState.settings.latestSyncMinutes);
  }

  Future<void> handlePermissionActionImpl(String permissionId) async {
    await AppPrefsStore.markPermissionRequested(permissionId);

    if (permissionId == 'android.location' ||
        permissionId == 'android.background_location') {
      final accessBefore = await _locationCaptureService.inspectAccess();
      _locationAccess = accessBefore;

      if (!accessBefore.serviceEnabled) {
        await refreshSystemPermissionStateImpl(notify: false);
        commitStateImpl(
          'Служба геолокации выключена. Включи GPS в системных настройках и повтори действие.',
          tone: FlashTone.info,
        );
        restartGpsPolicyLoopImpl();
        return;
      }

      final isBackgroundPermission =
          permissionId == 'android.background_location';
      final alreadyGranted = isBackgroundPermission
          ? accessBefore.backgroundGranted
          : accessBefore.permissionGranted;

      if (alreadyGranted) {
        await refreshSystemPermissionStateImpl(notify: false);
        commitStateImpl('Состояние геолокации проверено.');
        restartGpsPolicyLoopImpl();
        return;
      }

      if (accessBefore.deniedForever) {
        await refreshSystemPermissionStateImpl(notify: false);
        commitStateImpl(
          'Android больше не показывает этот доступ автоматически. Открой настройки приложения и включи геолокацию вручную.',
          tone: FlashTone.info,
        );
        restartGpsPolicyLoopImpl();
        return;
      }

      await Geolocator.requestPermission();
      await refreshSystemPermissionStateImpl(notify: false);
      final grantedNow = isBackgroundPermission
          ? _locationAccess.backgroundGranted
          : _locationAccess.permissionGranted;
      commitStateImpl(
        grantedNow
            ? isBackgroundPermission
                ? 'Фоновая геолокация обновлена.'
                : 'Доступ к геолокации обновлён.'
            : _locationAccess.deniedForever
                ? 'Android перевёл геолокацию в ручной режим. Дальше доступ нужно включать через настройки приложения.'
                : isBackgroundPermission
                    ? 'Фоновая геолокация пока не выдана. Повтори запрос или включи её вручную в настройках приложения.'
                    : 'Геолокация пока не выдана. Повтори запрос или включи её вручную в настройках приложения.',
        tone: grantedNow ? FlashTone.success : FlashTone.info,
      );
      restartGpsPolicyLoopImpl();
      return;
    }

    if (permissionId == 'android.bluetooth' ||
        permissionId == 'android.body_sensors' ||
        permissionId == 'android.notifications') {
      if (!isPermissionGranted(permissionId)) {
        _platformRuntime =
            await _platformBridgeService.requestRuntimePermission(permissionId);
      } else {
        _platformRuntime = await _platformBridgeService.inspectRuntime();
      }

      await refreshSystemPermissionStateImpl(notify: false);
      final granted = isPermissionGranted(permissionId);
      commitStateImpl(
        granted
            ? 'Системный доступ обновлён.'
            : 'Системный доступ не выдан. Если Android больше не показывает диалог, открой настройки приложения и включи его вручную.',
        tone: granted ? FlashTone.success : FlashTone.info,
      );
      return;
    }

    await refreshSystemPermissionStateImpl(notify: false);
    commitStateImpl(
      'Для "$permissionId" автоматический runtime-bridge ещё не подключён. Сейчас доступ можно только проверить вручную.',
      tone: FlashTone.info,
    );
  }

  Future<void> openAppSettingsImpl() async {
    final opened = await _platformBridgeService.openAppSettings();
    if (!opened) {
      commitStateImpl(
        'Не удалось открыть системные настройки приложения.',
        tone: FlashTone.danger,
      );
      return;
    }
    setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки приложения открыты.',
      ),
    );
  }

  Future<void> openLocationSettingsImpl() async {
    final opened = await _platformBridgeService.openLocationSettings();
    if (!opened) {
      commitStateImpl(
        'Не удалось открыть системные настройки геолокации.',
        tone: FlashTone.danger,
      );
      return;
    }
    setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки геолокации открыты.',
      ),
    );
  }

  Future<void> captureCurrentLocationImpl() async {
    final permissionRequestedBefore =
        await AppPrefsStore.hasRequestedPermission('android.location');
    if (!permissionRequestedBefore) {
      await AppPrefsStore.markPermissionRequested('android.location');
    }

    final result = await captureAndPersistLocationImpl(
      requestPermissionIfNeeded: !permissionRequestedBefore,
      fromPolicyLoop: false,
    );
    if (!result.isSuccess) {
      commitStateImpl(
        result.message,
        tone: result.status == LocationCaptureStatus.error ||
                result.status == LocationCaptureStatus.permissionDeniedForever
            ? FlashTone.danger
            : FlashTone.info,
      );
      return;
    }

    commitStateImpl(result.message);
  }

  Future<void> sendNotificationPreview(String type) async {
    final payload = switch (type) {
      'new_data' => (
          title: 'Watch Guard',
          body:
              'Проверка уведомления: новые локальные данные сохранены в SQLite.',
          id: 8804,
        ),
      'upload_success' => (
          title: 'Watch Guard',
          body:
              'Проверка уведомления: пакет данных успешно отправлен. Реально сработает после серверного этапа.',
          id: 8805,
        ),
      _ => (
          title: 'Watch Guard',
          body:
              'Проверка уведомления: нужен ручной sync, открой companion app и повтори refresh.',
          id: 8803,
        ),
    };
    final shown = await _platformBridgeService.showLocalNotification(
      title: payload.title,
      body: payload.body,
      notificationId: payload.id,
    );
    _commit(
      shown
          ? 'Уведомление отправлено.'
          : 'Не удалось показать уведомление. Проверь системный доступ к уведомлениям.',
      tone: shown ? FlashTone.success : FlashTone.info,
    );
  }

  void restartGpsPolicyLoopImpl() {
    if (kIsWeb || headlessRuntimeOwnsCollection) {
      _gpsPolicyService.stop();
      return;
    }

    _gpsPolicyService.restart(
      settings: prefsState.settings,
      onTick: runGpsPolicyTickImpl,
    );
  }

  Future<GpsPolicyOutcome> runGpsPolicyTickImpl() async {
    final access = await _locationCaptureService.inspectAccess();
    await refreshSystemPermissionStateImpl(notify: false);

    if (!access.serviceEnabled || !access.permissionGranted) {
      return GpsPolicyOutcome(
        nextDelay: standardGpsDelayImpl(),
      );
    }

    final result = await captureAndPersistLocationImpl(
      requestPermissionIfNeeded: false,
      fromPolicyLoop: true,
      silentOnSuccess: true,
    );
    return GpsPolicyOutcome(
      nextDelay: result.isSuccess && !result.meetsAccuracyTarget
          ? poorAccuracyGpsDelayImpl()
          : standardGpsDelayImpl(),
    );
  }

  Duration standardGpsDelayImpl() =>
      Duration(minutes: max(1, prefsState.settings.gpsIntervalMinutes));

  Duration poorAccuracyGpsDelayImpl() => Duration(
        minutes: max(1, prefsState.settings.gpsRetryPoorAccuracyMinutes),
      );

  List<String> requiredPermissionIdsForCurrentFlowImpl() {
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
          'android.body_sensors',
          'android.background_location',
        ],
      'vendor_sdk' => <String>[
          'android.notifications',
          'android.bluetooth',
          'android.location',
          'android.background_location',
        ],
      _ => <String>[
          'android.notifications',
          'android.bluetooth',
          'android.location',
          'android.background_location',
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
      'В SQLite появляются новые vitals/location/device state записи.',
    ];
  }

  Future<LocationCaptureResult> captureAndPersistLocationImpl({
    required bool requestPermissionIfNeeded,
    required bool fromPolicyLoop,
    bool silentOnSuccess = false,
  }) async {
    final active = activeDevice;
    final result = await _locationCaptureService.captureCurrentPosition(
      prefsState.settings,
      requestPermissionIfNeeded: requestPermissionIfNeeded,
    );

    syncLocationPermissionGrantsImpl(
      granted: result.permissionGranted,
      backgroundGranted: result.backgroundGranted,
    );
    _platformRuntime = await _platformBridgeService.inspectRuntime();

    if (!result.isSuccess || result.point == null) {
      if (!fromPolicyLoop &&
          prefsState.settings.notifyManualSyncNeeded &&
          !silentOnSuccess) {
        await _notifyEventIfAllowed(
          key: 'manual_sync_needed',
          marker: result.status.name,
          title: 'Watch Guard',
          body: result.message,
          notificationId: 8803,
          minMinutes: 15,
        );
      }
      _notify();
      await persistStateImpl();
      return result;
    }

    final point = result.point!;
    final lastLocation = latestLocationRecord;
    final shouldSkipInsert = result.meetsAccuracyTarget &&
        lastLocation != null &&
        distanceFromLastLocationMetersImpl(point, lastLocation) <
            prefsState.settings.gpsMinDistanceM;

    if (!shouldSkipInsert) {
      final record = DeviceLocationRecord(
        id: 'loc-${DateTime.now().microsecondsSinceEpoch}',
        wardId: currentWardStorageId,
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
      await _localDatabase.insertLocation(record);
      await refreshLocalDatabaseStateImpl();
    }

    replaceWardImpl(
      selectedWard.copyWith(
        locationLabel: point.coordinateLabel,
        locationAge: 'только что',
        note: shouldSkipInsert
            ? 'GPS-точка почти не изменилась. Лишняя запись в локальную базу не добавлена.'
            : result.message,
      ),
    );

    if (!fromPolicyLoop &&
        prefsState.settings.notifyNewData &&
        !silentOnSuccess) {
      await _notifyEventIfAllowed(
        key: 'gps_new_data',
        marker: point.measuredAtIso,
        title: 'Watch Guard',
        body: result.message,
        notificationId: 8804,
        minMinutes: 2,
      );
    }

    _notify();
    await persistStateImpl();
    return result;
  }

  double distanceFromLastLocationMetersImpl(
    CapturedLocationPoint point,
    DeviceLocationRecord lastLocation,
  ) {
    return Geolocator.distanceBetween(
      point.latitude,
      point.longitude,
      lastLocation.latitude,
      lastLocation.longitude,
    );
  }

  String formatTimestampLabelImpl(String? isoString) {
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

  Future<void> refreshLocalDatabaseStateImpl() async {
    final wardId = currentWardStorageId;
    final deviceId = activeDevice?.deviceId;
    _localDatabaseSummary = await _localDatabase.loadSummary(
      wardId: wardId,
      deviceId: deviceId,
    );
    _recentVitalRecords = await _localDatabase.loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
    _recentLocationRecords = await _localDatabase.loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
    _recentDeviceStateRecords = await _localDatabase.loadRecentDeviceStates(
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
    rebuildSelectedWardFromLocalSummaryImpl();
  }

  void rebuildSelectedWardFromLocalSummaryImpl() {
    final previous = uiSummary.selectedWard;
    final latestVital = latestVitalRecord;
    final latestLocation = latestLocationRecord;
    final latestDeviceState = latestDeviceStateRecord;
    final binding = activeDevice;
    final control = prefsState.controlForm;
    final wardId = currentWardStorageId;
    final displayName = control.fullName.trim().isNotEmpty
        ? control.fullName.trim()
        : previous.name.trim().isNotEmpty &&
                previous.name != Ward.placeholder().name
            ? previous.name
            : (binding?.watchModel.isNotEmpty == true
                ? 'Носитель · ${binding!.watchModel}'
                : 'Данные ещё не получены');
    final pulseHistory = _recentVitalRecords
        .take(12)
        .map((item) => item.pulse)
        .toList(growable: false)
        .reversed
        .toList(growable: false);
    final next = previous.copyWith(
      id: wardId,
      name: displayName,
      relation: previous.relation.isNotEmpty ? previous.relation : 'носитель',
      locationLabel: latestLocation?.coordinateLabel ?? previous.locationLabel,
      locationAge: latestLocation == null
          ? 'Нет данных'
          : formatTimestampLabelImpl(latestLocation.measuredAtIso),
      online: latestDeviceState?.isConnected ?? binding?.isConnected ?? false,
      lastPulse: latestVital?.pulse ?? previous.lastPulse,
      spo2: latestVital?.spo2 ?? previous.spo2,
      batteryPct: latestDeviceState?.batteryPct ??
          latestVital?.batteryPct ??
          binding?.batteryPct ??
          previous.batteryPct,
      syncAge: latestVital != null
          ? formatTimestampLabelImpl(latestVital.measuredAtIso)
          : latestDeviceState != null
              ? formatTimestampLabelImpl(latestDeviceState.recordedAtIso)
              : previous.syncAge,
      note: latestDeviceState?.statusText.isNotEmpty == true
          ? latestDeviceState!.statusText
          : latestLocation?.provider.isNotEmpty == true
              ? 'GPS: ${latestLocation!.provider}'
              : previous.note,
      doctor: previous.doctor,
      doctorPhone: previous.doctorPhone,
      emergencyNote: previous.emergencyNote,
      permissions: previous.permissions,
      pulseHistory: pulseHistory,
      alerts: previous.alerts,
    );
    replaceWardImpl(next);
  }

  void syncLocationPermissionGrantsImpl({
    required bool granted,
    required bool backgroundGranted,
  }) {
    final next = <String, bool>{
      ..._deviceLab.defaultPermissionGrants,
      ...deviceRuntime.permissionGrants,
    };
    next['android.location'] = granted;
    next['android.background_location'] = backgroundGranted;
    _deviceRuntime = deviceRuntime.copyWith(permissionGrants: next);
  }

  Future<void> _persistDeviceStateRecord(
    DeviceBinding binding, {
    required String syncState,
    required String statusText,
    String? sourceAdapterId,
  }) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();
    await _localDatabase.insertDeviceState(
      DeviceStateRecord(
        id: 'device-${DateTime.now().microsecondsSinceEpoch}',
        wardId: currentWardStorageId,
        deviceId: binding.deviceId,
        sourceAdapterId: sourceAdapterId ?? binding.adapterId,
        recordedAtIso: binding.lastSyncAtIso ?? nowIso,
        receivedAtIso: nowIso,
        isConnected: binding.isConnected,
        batteryPct: binding.batteryPct,
        syncState: syncState,
        statusText: statusText,
        gattServiceCount: binding.gattServiceCount,
        gattCharacteristicCount: binding.gattCharacteristicCount,
        uploadState: 'queued',
      ),
    );
  }

  void applyConnectedDeviceImpl(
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

    _deviceRuntime = deviceRuntime.copyWith(
      connectedDevices: updatedDevices,
      activeDeviceId: binding.deviceId,
      deviceBinding: binding,
      selectedAdapterId: binding.adapterId,
    );
    _prefsState = prefsState.copyWith(
      controlForm: prefsState.controlForm.copyWith(
        watchModel: binding.watchModel,
        sourceType: binding.adapterId,
      ),
    );
    if (shouldNotify) {
      _notify();
    }
    unawaited(refreshLocalDatabaseStateImpl());
    unawaited(persistStateImpl());
  }

  void replaceWardImpl(Ward nextWard) {
    if (uiSummary.wards.isEmpty) {
      _uiSummary = uiSummary.copyWith(
        wards: <Ward>[nextWard],
        selectedWardId: nextWard.id,
      );
      return;
    }

    final wards = uiSummary.wards
        .map((item) => item.id == nextWard.id ? nextWard : item)
        .toList();
    _uiSummary = uiSummary.copyWith(wards: wards);
  }

  void setWardSyncStateImpl({
    required bool syncing,
    required double progress,
    required String status,
  }) {
    _isSyncingWard = syncing;
    _wardSyncProgress = progress;
    _wardSyncStatus = status;
    _notify();
  }

  void commitStateImpl(String message, {FlashTone tone = FlashTone.success}) {
    setFlash(FlashMessage(tone: tone, text: message));
    unawaited(persistStateImpl());
  }

  Future<void> persistStateImpl() async {
    await Future.wait(<Future<void>>[
      AppPrefsStore.savePrefsState(_prefsState),
      AppPrefsStore.saveDeviceRuntime(_deviceRuntime),
      AppPrefsStore.saveUiSummary(_uiSummary),
    ]);
  }

  Future<void> _notifyEventIfAllowed({
    required String key,
    required String title,
    required String body,
    required int notificationId,
    String? marker,
    int minMinutes = 0,
  }) async {
    final canNotify = await AppPrefsStore.shouldNotifyEvent(
      key,
      marker: marker,
      minMinutes: minMinutes,
    );
    if (!canNotify) {
      return;
    }
    final shown = await _platformBridgeService.showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    if (shown) {
      await AppPrefsStore.markEventNotified(key, marker: marker);
    }
  }
}
