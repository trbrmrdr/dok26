part of 'app_controller.dart';

extension AppControllerRuntime on AppController {
  static const Duration _healthConnectRateLimitBackoff = Duration(minutes: 5);
  String get currentFreshnessTarget =>
      knownWatchProfile?.freshnessTarget ?? _fallbackFreshnessTarget();

  List<String> get currentSyncNowSteps =>
      knownWatchProfile?.syncNowSteps ?? _fallbackSyncSteps();

  List<String> get currentTroubleshooting =>
      knownWatchProfile?.troubleshooting ?? _fallbackTroubleshooting();

  List<String> get currentFreshnessChecks =>
      knownWatchProfile?.freshnessChecks ?? _fallbackFreshnessChecks();

  Future<void> initializeLocalRuntime() async {
    await refreshSystemPermissionStateImpl(notify: false);
    await ensureBackgroundRuntimeImpl(reason: 'bootstrap');
    await refreshLocalDatabaseStateImpl();
    restartCollectionLoopsImpl();
    await refreshServerReachabilityImpl(notify: false);
    await checkAppUpdateImpl(notify: false);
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
    unawaited(handlePermissionActionImpl(permissionId).then((_) {}));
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
      await NotificationsLayer.showLocalNotification(
        _notificationsLayerContext,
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
    await StorageLayer.clearAll(_storageContext);
    _recentVitalRecords = const <DeviceVitalRecord>[];
    _recentMetricRecords = const <DeviceMetricRecord>[];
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
        text: 'Локальная база очищена.',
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

  Future<void> refreshSystemPermissionStateImpl({
    bool notify = true,
    bool resolveHealthConnectPermissions = false,
  }) async {
    await PermissionsLayer.refreshSystemPermissionState(
      _permissionsLayerContext,
      notify: notify,
      resolveHealthConnectPermissions: resolveHealthConnectPermissions,
    );
  }

  Future<void> onAppLifecycleChangedImpl(AppLifecycleState state) async {
    if (state == AppLifecycleState.resumed) {
      await refreshSystemPermissionStateImpl();
      await ensureBackgroundRuntimeImpl(reason: 'resume');
      restartCollectionLoopsImpl();
      await checkAppUpdateImpl(notify: false);
      await tryAutoRefreshAfterResume();
      return;
    }

    if (state == AppLifecycleState.detached) {
      _gpsPolicyService.stop();
      _watchRefreshTimer?.cancel();
      _appUpdateTimer?.cancel();
    }
  }

  Future<void> restoreAfterBootIfNeeded() async {
    final outcome = await BootLayer.restoreAfterBoot(_bootLayerContext);
    _platformRuntime = outcome.runtimeSnapshot;
    if (outcome.flash != null) {
      setFlash(outcome.flash);
    }
  }

  Future<void> ensureBackgroundRuntimeImpl({
    required String reason,
  }) async {
    _platformRuntime = await BootLayer.ensureBackgroundRuntime(
      _bootLayerContext,
      reason: reason,
    );
  }

  Future<void> tryAutoRefreshAfterResume({bool force = false}) async {
    if (headlessRuntimeOwnsCollection) {
      return;
    }
    if (kIsWeb) {
      return;
    }

    final current = activeDevice;
    if (current == null) {
      if (!hasHealthConnectAvailable || _isHealthConnectBackoffActive()) {
        return;
      }
      final latestIso = latestMetricRecord?.measuredAtIso ??
          latestVitalRecord?.measuredAtIso ??
          latestDeviceStateRecord?.recordedAtIso;
      if (!force && !_isRefreshStale(latestIso)) {
        return;
      }
      await refreshSelectedWard();
      return;
    }

    if (current.isTestDevice) {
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
    return TimeHelper.isIsoOlderThanSeconds(
      isoString,
      max(1, prefsState.settings.latestSyncSeconds),
    );
  }

  Future<AppPermissionActionOutcome> handlePermissionActionImpl(
    String permissionId,
  ) async {
    final outcome = await PermissionsLayer.handlePermissionAction(
      _permissionsLayerContext,
      permissionId,
    );
    final shouldRestartRuntime = !outcome.openedExternalSurface &&
        (outcome.changed ||
            outcome.status == AppPermissionActionOutcomeStatus.granted ||
            outcome.status == AppPermissionActionOutcomeStatus.partial ||
            outcome.status == AppPermissionActionOutcomeStatus.refreshed);
    if (shouldRestartRuntime) {
      await ensureBackgroundRuntimeImpl(reason: 'permission_$permissionId');
      restartCollectionLoopsImpl();
      await tryAutoRefreshAfterResume(force: true);
      await _runUploadTick(force: true);
    }
    return outcome;
  }

  Future<AppPermissionActionOutcome> openAppSettingsImpl() async {
    return PermissionsLayer.openAppSettings(_permissionsLayerContext);
  }

  Future<AppPermissionActionOutcome> openInstallUnknownAppsSettingsImpl() {
    return PermissionsLayer.handlePermissionAction(
      _permissionsLayerContext,
      'android.apk_install',
    );
  }

  Future<AppPermissionActionOutcome> openLocationSettingsImpl() async {
    return PermissionsLayer.openLocationSettings(_permissionsLayerContext);
  }

  Future<AppPermissionActionOutcome> openHealthConnectSettingsImpl() async {
    return PermissionsLayer.openHealthConnectSettings(_permissionsLayerContext);
  }

  Future<AppPermissionActionOutcome> openHealthConnectManageAccessImpl() async {
    return PermissionsLayer.openHealthConnectManageAccess(
      _permissionsLayerContext,
    );
  }

  Future<void> captureCurrentLocationImpl() async {
    final result = await GpsLayer.captureCurrentLocation(_gpsLayerContext);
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

    commitStateImpl('GPS обновлён. ${result.message}');
  }

  Future<void> sendNotificationPreview(String type) async {
    final result =
        await NotificationsLayer.sendPreview(_notificationsLayerContext, type);
    _commit(
      result.shown
          ? 'Уведомление отправлено.'
          : 'Не удалось показать уведомление. Проверь системный доступ к уведомлениям.',
      tone: result.shown ? FlashTone.success : FlashTone.info,
    );
  }

  void restartGpsPolicyLoopImpl() =>
      GpsLayer.restartPolicyLoop(_gpsLayerContext);

  void restartCollectionLoopsImpl() {
    restartGpsPolicyLoopImpl();
    restartWatchRefreshLoopImpl();
    restartUploadLoopImpl();
    restartServerReachabilityLoopImpl();
    restartAppUpdateLoopImpl();
  }

  void _restartPolicyDrivenLoops() {
    restartGpsPolicyLoopImpl();
    restartWatchRefreshLoopImpl();
    restartUploadLoopImpl();
    restartAppUpdateLoopImpl();
  }

  void restartAppUpdateLoopImpl() {
    _appUpdateTimer?.cancel();
    if (kIsWeb) {
      return;
    }

    unawaited(checkAppUpdateImpl(notify: false));
    _appUpdateTimer = Timer.periodic(
      Duration(
        seconds: max(30, prefsState.settings.appUpdateCheckIntervalSeconds),
      ),
      (_) => unawaited(checkAppUpdateImpl(notify: false)),
    );
  }

  Future<void> checkAppUpdateImpl({
    bool force = false,
    bool notify = true,
  }) async {
    if (_appUpdateInFlight) {
      return;
    }
    _appUpdateInFlight = true;
    try {
      _appUpdateState = await AppUpdateService.checkForUpdate(
        settings: prefsState.settings,
        notificationsContext: _notificationsLayerContext,
        force: force,
        allowInstall: true,
      );
      runtimeLog('update', _appUpdateState.message);
      if (notify ||
          _appUpdateState.updateAvailable ||
          _appUpdateState.status == 'failed' ||
          _appUpdateState.status == 'installing') {
        _notify();
      }
    } finally {
      _appUpdateInFlight = false;
    }
  }

  Future<void> installAppUpdateImpl() async {
    if (_appUpdateInFlight) {
      return;
    }
    _appUpdateInFlight = true;
    try {
      _appUpdateState = await AppUpdateService.installLatest(
        settings: prefsState.settings,
        notificationsContext: _notificationsLayerContext,
      );
      setFlash(
        FlashMessage(
          tone: _appUpdateState.status == 'failed'
              ? FlashTone.danger
              : FlashTone.info,
          text: _appUpdateState.message,
        ),
      );
      _notify();
    } finally {
      _appUpdateInFlight = false;
    }
  }

  Future<void> cancelAppUpdateImpl() async {
    _appUpdateState = await AppUpdateService.cancelActiveDownload(
      notificationsContext: _notificationsLayerContext,
    );
    setFlash(
      FlashMessage(
        tone: FlashTone.info,
        text: _appUpdateState.message,
      ),
    );
    _notify();
  }

  void restartUploadLoopImpl() {
    _uploadTimer?.cancel();

    unawaited(_runUploadTick());
    _uploadTimer = Timer.periodic(
      Duration(seconds: max(1, prefsState.settings.uploadIntervalSeconds)),
      (_) => unawaited(_runUploadTick()),
    );
  }

  void restartServerReachabilityLoopImpl() {
    _serverHealthTimer?.cancel();
    unawaited(refreshServerReachabilityImpl());
    _serverHealthTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(refreshServerReachabilityImpl()),
    );
  }

  Future<void> refreshServerReachabilityImpl({bool notify = true}) async {
    final previousAvailable = _serverSyncState.serverAvailable;
    _serverSyncState = await UploadService.checkServerReachability(settings);
    if (_serverSyncState.serverAvailable) {
      await syncServerPolicyImpl(notifyUser: notify);
    }
    if (notify || previousAvailable != _serverSyncState.serverAvailable) {
      _notify();
    }
  }

  Future<void> checkServerConnectionImpl() async {
    final result = await UploadService.checkServerConnection(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
    );
    _serverSyncState = await StorageLayer.loadServerSyncState();
    await _applyServerPolicyFromBootstrap(
      result.bootstrapResponse,
      notifyUser: true,
    );
    await refreshServerReachabilityImpl(notify: false);
    runtimeLog('upload', result.message);
    setFlash(
      FlashMessage(
        tone: result.isSuccess ? FlashTone.success : FlashTone.danger,
        text: result.message,
      ),
    );
    _notify();
  }

  Future<void> syncServerPolicyImpl({
    bool force = false,
    bool notifyUser = true,
  }) async {
    final policyIntervalSeconds = max(
      30,
      prefsState.settings.uploadIntervalSeconds,
    );
    if (!force &&
        !TimeHelper.isIsoOlderThanSeconds(
          _serverSyncState.lastPolicyFetchAtIso,
          policyIntervalSeconds,
        )) {
      return;
    }

    final result = await UploadService.refreshServerBootstrap(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
    );
    _serverSyncState = await StorageLayer.loadServerSyncState();
    if (result.bootstrapResponse == null) {
      _serverSyncState = _serverSyncState.copyWith(
        lastPolicyStatus: result.isSuccess
            ? 'missing'
            : 'failed: ${result.lastError ?? result.message}',
        lastPolicyFetchAtIso: DateTime.now().toUtc().toIso8601String(),
      );
      await StorageLayer.saveServerSyncState(_serverSyncState);
      return;
    }

    await _applyServerPolicyFromBootstrap(
      result.bootstrapResponse,
      notifyUser: notifyUser,
    );
  }

  Future<void> _applyServerPolicyFromBootstrap(
    Map<String, dynamic>? response, {
    required bool notifyUser,
  }) async {
    if (response == null) {
      return;
    }
    final result = ServerPolicyService.applyBootstrapResponse(
      prefsState: prefsState,
      serverSyncState: _serverSyncState,
      response: response,
    );
    _prefsState = result.prefsState;
    _serverSyncState = result.serverSyncState;
    await StorageLayer.savePrefsState(_prefsState);
    await StorageLayer.saveServerSyncState(_serverSyncState);

    if (result.settingsChanged) {
      _restartPolicyDrivenLoops();
    }

    if (notifyUser && result.revisionChanged) {
      await NotificationsLayer.notifyEventIfAllowed(
        _notificationsLayerContext,
        key: 'server_policy_changed',
        marker: _serverSyncState.lastPolicyRevision,
        title: 'Watch Guard',
        body:
            'Серверный конфиг активирован: GPS ${settings.gpsIntervalSeconds} сек, upload ${settings.uploadIntervalSeconds} сек.',
        notificationId: 8812,
      );
    }

    if (notifyUser && result.notice != null) {
      await NotificationsLayer.notifyEventIfAllowed(
        _notificationsLayerContext,
        key: 'server_notice',
        marker: result.notice!.id,
        title: result.notice!.title,
        body: result.notice!.body,
        notificationId: 8813,
      );
    }
  }

  Future<void> _runUploadTick({bool force = false}) async {
    if (headlessRuntimeOwnsCollection) {
      return;
    }
    final result = await UploadService.uploadDueChunks(
      storageContext: _storageContext,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      force: force,
    );
    runtimeLog('upload', result.message);
    _serverSyncState = await StorageLayer.loadServerSyncState();
    if (result.didUpload) {
      await refreshLocalDatabaseStateImpl();
      if (result.status == 'ok' && prefsState.settings.notifyUploadSuccess) {
        await NotificationsLayer.notifyEventIfAllowed(
          _notificationsLayerContext,
          key: 'upload_success',
          marker:
              '${result.locationRows}:${result.healthRows}:${DateTime.now().toUtc().toIso8601String()}',
          title: 'Watch Guard',
          body:
              'Сервер принял данные: GPS ${result.locationRows}, health ${result.healthRows}, state ${result.deviceStateRows}, logs ${result.runtimeLogRows}.',
          notificationId: 8805,
          minMinutes: 5,
        );
      }
      _notify();
    } else if (result.status == 'failed') {
      _notify();
    }
  }

  void restartWatchRefreshLoopImpl() {
    _watchRefreshTimer?.cancel();
    if (kIsWeb) {
      return;
    }

    unawaited(_runWatchRuntimeTick());
    _watchRefreshTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) => unawaited(_runWatchRuntimeTick()),
    );
  }

  Future<void> _runWatchRuntimeTick() async {
    await refreshLocalDatabaseStateImpl();
    runtimeLog(
      'watch-loop',
      'Tick: headlessOwns=$headlessRuntimeOwnsCollection, activeDevice=${activeDevice?.deviceId ?? 'none'}, latestDeviceState=${latestDeviceStateRecord?.syncState ?? 'none'}.',
    );
    if (headlessRuntimeOwnsCollection) {
      return;
    }
    await _runForegroundWatchRefreshTick();
  }

  Future<void> _runForegroundWatchRefreshTick() async {
    if (headlessRuntimeOwnsCollection || isSyncingWard) {
      return;
    }

    final current = activeDevice;
    if (current == null) {
      if (!hasHealthConnectAvailable) {
        return;
      }
      if (_isHealthConnectBackoffActive()) {
        runtimeLog(
          'watch-loop',
          'Foreground Health Connect fallback skipped because recent rate limit backoff is still active.',
        );
        return;
      }
      final latestIso = latestMetricRecord?.measuredAtIso ??
          latestVitalRecord?.measuredAtIso ??
          latestDeviceStateRecord?.recordedAtIso;
      if (!_isRefreshStale(latestIso)) {
        return;
      }
      await refreshSelectedWard();
      return;
    }

    if (current.isTestDevice || !isBluetoothEnabled) {
      return;
    }

    final latestIso =
        latestDeviceStateRecord?.recordedAtIso ?? current.lastSyncAtIso;
    if (!_isRefreshStale(latestIso)) {
      return;
    }

    await refreshSelectedWard();
  }

  Future<GpsPolicyOutcome> runGpsPolicyTickImpl() =>
      GpsLayer.runPolicyTick(_gpsLayerContext);

  List<String> requiredPermissionIdsForCurrentFlowImpl() {
    return PermissionsLayer.requiredPermissionIdsForCurrentFlow(
      _permissionsLayerContext,
    );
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

  String formatTimestampLabelImpl(String? isoString) =>
      TimeHelper.formatTimestampLabel(isoString);

  bool _isRecentHealthConnectRateLimited(DeviceStateRecord? record) {
    if (record == null) {
      return false;
    }
    final normalized = '${record.syncState} ${record.statusText}'.toLowerCase();
    if (!normalized.contains('rate_limited') &&
        !normalized.contains('rate limited request quota')) {
      return false;
    }
    final recordedAt = DateTime.tryParse(record.recordedAtIso)?.toUtc();
    if (recordedAt == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(recordedAt) <
        _healthConnectRateLimitBackoff;
  }

  bool _isHealthConnectBackoffActive() {
    final blockedUntil =
        DateTime.tryParse(platformRuntime.healthConnectRateLimitUntilIso ?? '')
            ?.toUtc();
    if (blockedUntil != null && blockedUntil.isAfter(DateTime.now().toUtc())) {
      return true;
    }
    return _isRecentHealthConnectRateLimited(latestDeviceStateRecord);
  }

  Future<void> refreshLocalDatabaseStateImpl() async {
    final wardId = currentWardStorageId;
    final deviceId = activeDevice?.deviceId;
    final nextLocalState = await StorageLayer.loadLocalState(
      _storageContext,
      wardId: wardId,
      deviceId: deviceId,
      limit: 24,
    );
    _localDatabaseSummary = nextLocalState.summary;
    _recentVitalRecords = nextLocalState.recentVitalRecords;
    _recentMetricRecords = nextLocalState.recentMetricRecords;
    _recentLocationRecords = nextLocalState.recentLocationRecords;
    _recentDeviceStateRecords = nextLocalState.recentDeviceStateRecords;
    _serverSyncState = await StorageLayer.loadServerSyncState();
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
        .where((item) => item.pulse > 0)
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
      lastPulse: latestVital != null && latestVital.pulse > 0
          ? latestVital.pulse
          : previous.lastPulse,
      spo2: latestVital != null && latestVital.spo2 > 0
          ? latestVital.spo2
          : previous.spo2,
      batteryPct: latestDeviceState?.batteryPct ??
          ((latestVital != null && latestVital.batteryPct > 0)
              ? latestVital.batteryPct
              : null) ??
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
    await StorageLayer.insertDeviceState(
      _storageContext,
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
    await StorageLayer.persistUiState(
      prefsState: _prefsState,
      deviceRuntime: _deviceRuntime,
      uiSummary: _uiSummary,
    );
  }
}
