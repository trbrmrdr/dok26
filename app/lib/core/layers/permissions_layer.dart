import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/app_permission.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/platform_bridge_models.dart';
import '../runtime/runtime_log.dart';
import '../services/browser_notification_service.dart';
import '../services/device_lab_service.dart';
import '../services/local_cache_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';

class PermissionsLayerContext {
  const PermissionsLayerContext({
    required this.deviceLab,
    required this.platformBridgeService,
    required this.browserNotificationService,
    required this.locationCaptureService,
    required this.readCurrentPlatform,
    required this.readSelectedAdapterId,
    required this.readPlatformRuntime,
    required this.writePlatformRuntime,
    required this.readLocationAccess,
    required this.writeLocationAccess,
    required this.readPermissionGrants,
    required this.writePermissionGrants,
    required this.notify,
    required this.persistState,
    required this.commit,
    required this.setFlash,
    required this.restartGpsPolicyLoop,
  });

  final DeviceLabService deviceLab;
  final PlatformBridgeService platformBridgeService;
  final BrowserNotificationService browserNotificationService;
  final LocationCaptureService locationCaptureService;
  final DebugPlatform Function() readCurrentPlatform;
  final String Function() readSelectedAdapterId;
  final PlatformRuntimeSnapshot Function() readPlatformRuntime;
  final void Function(PlatformRuntimeSnapshot runtime) writePlatformRuntime;
  final LocationAccessSnapshot Function() readLocationAccess;
  final void Function(LocationAccessSnapshot access) writeLocationAccess;
  final Map<String, bool> Function() readPermissionGrants;
  final void Function(Map<String, bool> grants) writePermissionGrants;
  final void Function() notify;
  final Future<void> Function() persistState;
  final void Function(String message, {FlashTone tone}) commit;
  final void Function(FlashMessage? message) setFlash;
  final void Function() restartGpsPolicyLoop;
}

class PermissionsLayer {
  PermissionsLayer._();

  static bool isPermissionGranted(
    PermissionsLayerContext context,
    String permissionId,
  ) =>
      _PermissionsLayerRuntime(context).isPermissionGranted(permissionId);

  static AppPermissionState permissionStateForId(
    PermissionsLayerContext context,
    String permissionId,
  ) =>
      _PermissionsLayerRuntime(context).permissionStateForId(permissionId);

  static List<AppPermissionState> permissionsForWatch(
    PermissionsLayerContext context,
    DebugWatchDevice watch,
  ) =>
      _PermissionsLayerRuntime(context).permissionsForWatch(watch);

  static List<String> requiredPermissionIdsForCurrentFlow(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).requiredPermissionIdsForCurrentFlow();

  static List<AppPermissionState> currentFlowPermissions(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).currentFlowPermissions();

  static List<AppPermissionState> blockingPermissions(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).blockingPermissions();

  static Future<void> refreshSystemPermissionState(
    PermissionsLayerContext context, {
    bool notify = true,
    bool resolveHealthConnectPermissions = false,
  }) =>
      _PermissionsLayerRuntime(context).refreshSystemPermissionState(
        notify: notify,
        resolveHealthConnectPermissions: resolveHealthConnectPermissions,
      );

  static Future<AppPermissionActionOutcome> handlePermissionAction(
    PermissionsLayerContext context,
    String permissionId,
  ) =>
      _PermissionsLayerRuntime(context).handlePermissionAction(permissionId);

  static Future<AppPermissionActionOutcome> openAppSettings(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).openAppSettings();

  static Future<AppPermissionActionOutcome> openLocationSettings(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).openLocationSettings();

  static Future<AppPermissionActionOutcome> openHealthConnectSettings(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).openHealthConnectSettings();

  static Future<AppPermissionActionOutcome> openHealthConnectManageAccess(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).openHealthConnectManageAccess();
}

class _PermissionsLayerRuntime {
  const _PermissionsLayerRuntime(this.context);

  final PermissionsLayerContext context;

  PlatformRuntimeSnapshot get _platformRuntime => context.readPlatformRuntime();
  LocationAccessSnapshot get _locationAccess => context.readLocationAccess();

  bool isPermissionGranted(String permissionId) {
    return context.readPermissionGrants()[permissionId] ??
        context.deviceLab.defaultPermissionGrants[permissionId] ??
        false;
  }

  AppPermissionState permissionStateForId(String permissionId) {
    final definition = context.deviceLab.permissionById(permissionId);
    final healthConnectMissingLabels = _healthConnectMissingLabels();

    if (permissionId == 'android.health_connect' &&
        !isPermissionGranted(permissionId)) {
      if (_platformRuntime.healthConnectManualPermissionMode) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'ручной режим',
          statusNote: _platformRuntime.healthConnectUnsupportedReason ??
              'На этой версии Android Health Connect открываем только через настройки. Автоматический SDK-запрос прав отключён, чтобы не ловить зависание provider.',
          actionLabel: 'Открыть Health Connect',
          actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
        );
      }

      if (_platformRuntime.healthConnectProviderUpdateRequired) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'нужно обновить',
          statusNote:
              'Health Connect требует установки или обновления provider/onboarding перед выдачей read-доступов.',
          actionLabel: 'Открыть Health Connect',
          actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
        );
      }

      if (!_platformRuntime.healthConnectInstalled ||
          !_platformRuntime.healthConnectAvailable) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'не готов',
          statusNote:
              'На устройстве ещё нет готового Health Connect runtime. Сначала открой его, установи или заверши onboarding.',
          actionLabel: 'Открыть Health Connect',
          actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
        );
      }

      if (_platformRuntime.healthConnectAvailable &&
          !_platformRuntime.healthConnectPermissionRequestAvailable) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'только вручную',
          statusNote:
              'Health Connect runtime найден, но системный экран выдачи прав не найден. Открой Health Connect и проверь Manage access вручную.',
          actionLabel: 'Открыть Health Connect',
          actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
        );
      }
    }

    if (isPermissionGranted(permissionId)) {
      if (permissionId == 'android.health_connect' &&
          !_platformRuntime.healthConnectAvailable) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'runtime off',
          statusNote:
              'Права были выданы раньше, но текущий Health Connect runtime сейчас недоступен. Проверь provider или системный onboarding.',
          actionLabel: 'Открыть Health Connect',
          actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
        );
      }

      if (permissionId == 'android.health_connect' &&
          healthConnectMissingLabels.isNotEmpty) {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.partial,
          statusLabel: 'частично',
          statusNote:
              'Health Connect подключён частично. Ещё не выданы: $healthConnectMissingLabels.',
          actionLabel: 'Довыдать',
          actionIntent: AppPermissionActionIntent.request,
        );
      }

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

      if (permissionId == 'android.apk_install') {
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.granted,
          statusLabel: 'готово',
          statusNote:
              'Android разрешил этому приложению открывать установку скачанных APK для dev-автообновления.',
          actionLabel: 'Проверить',
          actionIntent: AppPermissionActionIntent.refresh,
        );
      }

      return AppPermissionState(
        definition: definition,
        status: AppPermissionStatus.granted,
        statusLabel: 'дано',
        statusNote: permissionId == 'android.health_connect'
            ? 'Read-доступы к Health Connect уже выданы: heart rate / SpO2 / steps.'
            : 'Доступ уже выдан и сейчас учитывается в runtime.',
        actionLabel: permissionId == 'android.health_connect'
            ? (_platformRuntime.healthConnectManageAccessAvailable
                ? 'Manage access'
                : 'Открыть Health Connect')
            : 'Проверить',
        actionIntent: permissionId == 'android.health_connect'
            ? (_platformRuntime.healthConnectManageAccessAvailable
                ? AppPermissionActionIntent.openHealthConnectManageAccess
                : AppPermissionActionIntent.openHealthConnectSettings)
            : AppPermissionActionIntent.refresh,
      );
    }

    switch (permissionId) {
      case 'web.notifications':
        if (context.readPermissionGrants()['web.notifications.supported'] ==
            false) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.blocked,
            statusLabel: 'нет API',
            statusNote:
                'Этот браузер не поддерживает Notification API. Запрашивать такой доступ здесь нельзя.',
            actionLabel: 'Проверить',
            actionIntent: AppPermissionActionIntent.refresh,
          );
        }
        break;
      case 'web.location':
        if (!_locationAccess.serviceEnabled) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.serviceDisabled,
            statusLabel: 'недоступно',
            statusNote:
                'Браузер не отдаёт геопозицию. Нужен HTTPS/localhost и включённая геолокация в browser или системе.',
            actionLabel: 'Проверить',
            actionIntent: AppPermissionActionIntent.refresh,
          );
        }
        break;
      case 'android.apk_install':
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.needsSettings,
          statusLabel: 'нужны настройки',
          statusNote:
              'Для автоматического обновления Android должен разрешить установку APK из Watch Guard. Это не влияет на GPS, watch SDK или Health Connect.',
          actionLabel: 'Разрешить установку',
          actionIntent:
              AppPermissionActionIntent.openInstallUnknownAppsSettings,
        );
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
                'Служба геолокации выключена на телефоне. Без неё нельзя собрать GPS, а часть watch SDK может быть ограничена системой.',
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
      case 'android.health_connect':
        if (!_platformRuntime.healthConnectPermissionRequestAvailable) {
          return AppPermissionState(
            definition: definition,
            status: AppPermissionStatus.needsSettings,
            statusLabel: 'только вручную',
            statusNote:
                'Автоматический запрос Health Connect на этом устройстве недоступен. Открой Health Connect вручную и проверь доступы приложения.',
            actionLabel: 'Открыть Health Connect',
            actionIntent: AppPermissionActionIntent.openHealthConnectSettings,
          );
        }
        return AppPermissionState(
          definition: definition,
          status: AppPermissionStatus.requestable,
          statusLabel: 'нет read-доступа',
          statusNote: healthConnectMissingLabels.isEmpty
              ? definition.missingText
              : 'Не выданы права: $healthConnectMissingLabels.',
          actionLabel: 'Дать доступ',
          actionIntent: AppPermissionActionIntent.request,
        );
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
        .map(permissionStateForId)
        .toList(growable: false);
  }

  List<String> requiredPermissionIdsForCurrentFlow() {
    final adapterId = context.readSelectedAdapterId();
    if (kIsWeb) {
      return _webPermissionIdsForCurrentFlow();
    }

    if (context.readCurrentPlatform() == DebugPlatform.ios) {
      return switch (adapterId) {
        'health_layer' => <String>[
            'ios.notifications',
            'ios.healthkit',
            'ios.background_refresh',
          ],
        'zepp_app_sdk' => <String>[
            'ios.notifications',
          ],
        'haylou_fitcloud_sdk' => <String>[
            'ios.notifications',
            'ios.bluetooth',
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
          'android.background_location',
        ],
      'zepp_app_sdk' => <String>[
          'android.notifications',
        ],
      'haylou_fitcloud_sdk' => <String>[
          'android.notifications',
          'android.bluetooth',
          'android.location',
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

  List<AppPermissionState> currentFlowPermissions() {
    return _permissionIdsForPermissionController()
        .map(permissionStateForId)
        .toList(growable: false);
  }

  List<AppPermissionState> blockingPermissions() {
    return currentFlowPermissions().where((item) => item.isBlocking).toList();
  }

  Future<void> refreshSystemPermissionState({
    bool notify = true,
    bool resolveHealthConnectPermissions = false,
  }) async {
    final runtime = await context.platformBridgeService.inspectRuntime(
      resolveHealthConnectPermissions: resolveHealthConnectPermissions,
    );
    final locationAccess = await context.locationCaptureService.inspectAccess();
    final browserNotificationStatus = kIsWeb
        ? await context.browserNotificationService.inspectPermission()
        : BrowserNotificationPermissionStatus.unsupported;

    context.writePlatformRuntime(runtime);
    context.writeLocationAccess(locationAccess);

    final nextPermissionGrants = <String, bool>{
      ...context.deviceLab.defaultPermissionGrants,
      ...context.readPermissionGrants(),
      'android.bluetooth': runtime.bluetoothPermissionGranted,
      'android.activity': runtime.activityRecognitionPermissionGranted,
      'android.body_sensors': runtime.bodySensorsPermissionGranted,
      'android.health_connect': runtime.healthConnectPermissionsGranted,
      'android.notifications': runtime.notificationPermissionGranted,
      'android.apk_install': runtime.apkInstallPermissionGranted,
      'android.location': locationAccess.permissionGranted,
      'android.background_location': locationAccess.backgroundGranted,
      'web.location': kIsWeb && locationAccess.permissionGranted,
      'web.notifications': kIsWeb &&
          browserNotificationStatus ==
              BrowserNotificationPermissionStatus.granted,
      'web.notifications.supported': !kIsWeb ||
          browserNotificationStatus !=
              BrowserNotificationPermissionStatus.unsupported,
    };

    context.writePermissionGrants(nextPermissionGrants);
    runtimeLog(
      'perm',
      kIsWeb
          ? 'Permission refresh: webLocation=${locationAccess.permissionGranted}, webNotifications=$browserNotificationStatus.'
          : 'Permission refresh: notifications=${runtime.notificationPermissionGranted}, bluetooth=${runtime.bluetoothPermissionGranted}, location=${locationAccess.permissionGranted}, backgroundLocation=${locationAccess.backgroundGranted}, healthConnect=${runtime.healthConnectPermissionsGranted}, healthConnectMissing=${runtime.missingHealthConnectPermissions}.',
    );
    if (!kIsWeb &&
        runtime.healthConnectPermissionsGranted &&
        runtime.missingHealthConnectPermissions.isNotEmpty) {
      runtimeLog(
        'perm',
        'Suspicious partial Health Connect grant: granted=true but missing=${runtime.missingHealthConnectPermissions}.',
      );
    }
    if (!kIsWeb &&
        runtime.notificationPermissionGranted &&
        !runtime.notificationsEnabled) {
      runtimeLog(
        'perm',
        'Suspicious notification state: permission granted but notifications are disabled in app settings.',
      );
    }
    if (kIsWeb &&
        browserNotificationStatus ==
            BrowserNotificationPermissionStatus.unsupported) {
      runtimeLog(
        'perm',
        'Web notifications are unsupported and will be hidden from Permission Center.',
      );
    }

    if (notify) {
      context.notify();
    }
    await context.persistState();
  }

  Future<AppPermissionActionOutcome> handlePermissionAction(
    String permissionId,
  ) async {
    await AppPrefsStore.markPermissionRequested(permissionId);
    final beforeSnapshot = _permissionSnapshot();
    runtimeLog(
      'perm',
      'Action started: permission=$permissionId, before=${beforeSnapshot[permissionId]}.',
    );

    try {
      if (kIsWeb) {
        return _handleWebPermissionAction(permissionId, beforeSnapshot);
      }

      if (permissionId == 'android.location' ||
          permissionId == 'android.background_location') {
        return _handleLocationPermissionAction(permissionId, beforeSnapshot);
      }

      if (permissionId == 'android.apk_install') {
        return _handleApkInstallPermissionAction(
          permissionId,
          beforeSnapshot,
        );
      }

      if (permissionId == 'android.bluetooth' ||
          permissionId == 'android.activity' ||
          permissionId == 'android.body_sensors' ||
          permissionId == 'android.health_connect' ||
          permissionId == 'android.notifications') {
        return _handleRuntimePermissionAction(permissionId, beforeSnapshot);
      }

      await refreshSystemPermissionState(notify: false);
      context.commit(
        'Для "$permissionId" автоматический runtime-bridge ещё не подключён. Сейчас доступ можно только проверить вручную.',
        tone: FlashTone.info,
      );
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.unsupported,
        message:
            'Автоматический runtime-bridge для $permissionId не подключён.',
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'perm',
        'Action failed: permission=$permissionId.',
        error: error,
        stackTrace: stackTrace,
      );
      context.commit(
        'Не удалось выполнить действие для "$permissionId": $error',
        tone: FlashTone.danger,
      );
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.failed,
        message: 'Permission action failed: $error',
      );
    }
  }

  Future<AppPermissionActionOutcome> _handleWebPermissionAction(
    String permissionId,
    Map<String, bool> beforeSnapshot,
  ) async {
    if (permissionId == 'web.notifications') {
      final status =
          await context.browserNotificationService.requestPermission();
      await refreshSystemPermissionState(notify: false);
      final granted = status == BrowserNotificationPermissionStatus.granted ||
          isPermissionGranted(permissionId);
      final unsupported =
          status == BrowserNotificationPermissionStatus.unsupported;
      context.commit(
        granted
            ? 'Уведомления браузера включены.'
            : unsupported
                ? 'Этот браузер не поддерживает локальные уведомления.'
                : 'Браузер не дал доступ к уведомлениям.',
        tone: granted ? FlashTone.success : FlashTone.info,
      );
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: unsupported
            ? AppPermissionActionOutcomeStatus.unsupported
            : granted
                ? AppPermissionActionOutcomeStatus.granted
                : AppPermissionActionOutcomeStatus.denied,
        message: 'Web notifications request returned $status.',
      );
    }

    if (permissionId == 'web.location') {
      await Geolocator.requestPermission();
      await refreshSystemPermissionState(notify: false);
      final granted = isPermissionGranted(permissionId);
      context.commit(
        granted
            ? 'Геопозиция браузера включена.'
            : 'Браузер не дал доступ к геопозиции. Проверь разрешения сайта и HTTPS/localhost.',
        tone: granted ? FlashTone.success : FlashTone.info,
      );
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: granted
            ? AppPermissionActionOutcomeStatus.granted
            : AppPermissionActionOutcomeStatus.denied,
        message: 'Web location request completed.',
      );
    }

    await refreshSystemPermissionState(notify: false);
    context.commit(
      'В web-версии доступ "$permissionId" нельзя запросить автоматически.',
      tone: FlashTone.info,
    );
    return _finishOutcome(
      permissionId: permissionId,
      beforeSnapshot: beforeSnapshot,
      status: AppPermissionActionOutcomeStatus.unsupported,
      message: 'Unsupported web permission: $permissionId.',
    );
  }

  Future<AppPermissionActionOutcome> _handleLocationPermissionAction(
    String permissionId,
    Map<String, bool> beforeSnapshot,
  ) async {
    final accessBefore = await context.locationCaptureService.inspectAccess();
    context.writeLocationAccess(accessBefore);

    if (!accessBefore.serviceEnabled) {
      await refreshSystemPermissionState(notify: false);
      context.commit(
        'Служба геолокации выключена. Включи GPS в системных настройках и повтори действие.',
        tone: FlashTone.info,
      );
      context.restartGpsPolicyLoop();
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.denied,
        message: 'Location service is disabled.',
      );
    }

    final isBackgroundPermission =
        permissionId == 'android.background_location';
    final alreadyGranted = isBackgroundPermission
        ? accessBefore.backgroundGranted
        : accessBefore.permissionGranted;

    if (alreadyGranted) {
      await refreshSystemPermissionState(notify: false);
      context.commit('Состояние геолокации проверено.');
      context.restartGpsPolicyLoop();
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.refreshed,
        message: 'Location permission was already granted; refreshed snapshot.',
      );
    }

    if (accessBefore.deniedForever) {
      await refreshSystemPermissionState(notify: false);
      context.commit(
        'Android больше не показывает этот доступ автоматически. Открой настройки приложения и включи геолокацию вручную.',
        tone: FlashTone.info,
      );
      context.restartGpsPolicyLoop();
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.denied,
        message: 'Location permission is denied forever and needs settings.',
      );
    }

    if (isBackgroundPermission) {
      final opened = await context.platformBridgeService.openAppSettings();
      await refreshSystemPermissionState(notify: false);
      context.commit(
        opened
            ? 'Android 11+ не выдаёт фоновую геолокацию из обычного диалога. В настройках приложения открой "Разрешения" -> "Геопозиция" и выбери "Разрешать всегда".'
            : 'Не удалось открыть настройки приложения для фоновой геолокации.',
        tone: opened ? FlashTone.info : FlashTone.danger,
      );
      context.restartGpsPolicyLoop();
      return _finishOutcome(
        permissionId: permissionId,
        beforeSnapshot: beforeSnapshot,
        status: opened
            ? AppPermissionActionOutcomeStatus.openedSettings
            : AppPermissionActionOutcomeStatus.failed,
        message: opened
            ? 'Opened app settings for background location.'
            : 'Failed to open app settings for background location.',
        openedExternalSurface: opened,
      );
    }

    await Geolocator.requestPermission();
    await refreshSystemPermissionState(notify: false);
    final grantedNow = context.readLocationAccess().permissionGranted;
    context.commit(
      grantedNow
          ? 'Доступ к геолокации обновлён.'
          : context.readLocationAccess().deniedForever
              ? 'Android перевёл геолокацию в ручной режим. Дальше доступ нужно включать через настройки приложения.'
              : 'Геолокация пока не выдана. Повтори запрос или включи её вручную в настройках приложения.',
      tone: grantedNow ? FlashTone.success : FlashTone.info,
    );
    context.restartGpsPolicyLoop();
    return _finishOutcome(
      permissionId: permissionId,
      beforeSnapshot: beforeSnapshot,
      status: grantedNow
          ? AppPermissionActionOutcomeStatus.granted
          : AppPermissionActionOutcomeStatus.denied,
      message: 'Android location request completed.',
    );
  }

  Future<AppPermissionActionOutcome> _handleApkInstallPermissionAction(
    String permissionId,
    Map<String, bool> beforeSnapshot,
  ) async {
    final opened =
        await context.platformBridgeService.openInstallUnknownAppsSettings();
    await refreshSystemPermissionState(notify: false);
    context.commit(
      opened
          ? 'Открыл настройки установки APK. Включи "Разрешить из этого источника" только если хочешь dev-автообновления.'
          : 'Не удалось открыть настройки установки APK.',
      tone: opened ? FlashTone.info : FlashTone.danger,
    );
    return _finishOutcome(
      permissionId: permissionId,
      beforeSnapshot: beforeSnapshot,
      status: opened
          ? AppPermissionActionOutcomeStatus.openedSettings
          : AppPermissionActionOutcomeStatus.failed,
      message: opened
          ? 'Opened install unknown apps settings.'
          : 'Failed to open install unknown apps settings.',
      openedExternalSurface: opened,
    );
  }

  Future<AppPermissionActionOutcome> _handleRuntimePermissionAction(
    String permissionId,
    Map<String, bool> beforeSnapshot,
  ) async {
    final resolveHealthConnectPermissions =
        permissionId == 'android.health_connect';
    final shouldRequest = !isPermissionGranted(permissionId) ||
        (permissionId == 'android.health_connect' &&
            _platformRuntime.missingHealthConnectPermissions.isNotEmpty);
    if (shouldRequest) {
      context.writePlatformRuntime(
        await context.platformBridgeService.requestRuntimePermission(
          permissionId,
        ),
      );
    } else {
      runtimeLog(
        'perm',
        'Skipped runtime request for $permissionId because it is already granted. Refreshing snapshot only.',
      );
      context.writePlatformRuntime(
        await context.platformBridgeService.inspectRuntime(
          resolveHealthConnectPermissions: resolveHealthConnectPermissions,
        ),
      );
    }

    await refreshSystemPermissionState(
      notify: false,
      resolveHealthConnectPermissions: resolveHealthConnectPermissions,
    );
    final state = permissionStateForId(permissionId);
    final granted = state.status == AppPermissionStatus.granted;
    final partial = state.status == AppPermissionStatus.partial;
    context.commit(
      granted
          ? permissionId == 'android.health_connect'
              ? 'Доступ к Health Connect обновлён.'
              : 'Системный доступ обновлён.'
          : partial
              ? 'Health Connect выдан частично. Ещё осталось: ${_healthConnectMissingLabels()}.'
              : permissionId == 'android.health_connect'
                  ? 'Read-доступ к Health Connect пока не выдан. Если системный диалог не помог, открой Health Connect и проверь Manage access.'
                  : 'Системный доступ не выдан. Если Android больше не показывает диалог, открой настройки приложения и включи его вручную.',
      tone: granted ? FlashTone.success : FlashTone.info,
    );
    return _finishOutcome(
      permissionId: permissionId,
      beforeSnapshot: beforeSnapshot,
      status: granted
          ? AppPermissionActionOutcomeStatus.granted
          : partial
              ? AppPermissionActionOutcomeStatus.partial
              : shouldRequest
                  ? AppPermissionActionOutcomeStatus.denied
                  : AppPermissionActionOutcomeStatus.unchanged,
      message: 'Runtime permission action completed for $permissionId.',
    );
  }

  Future<AppPermissionActionOutcome> openAppSettings() async {
    final beforeSnapshot = _permissionSnapshot();
    final opened = await context.platformBridgeService.openAppSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть системные настройки приложения.',
        tone: FlashTone.danger,
      );
      return _finishOutcome(
        permissionId: 'settings.app',
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.failed,
        message: 'Failed to open app settings.',
      );
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки приложения открыты.',
      ),
    );
    return _finishOutcome(
      permissionId: 'settings.app',
      beforeSnapshot: beforeSnapshot,
      status: AppPermissionActionOutcomeStatus.openedSettings,
      message: 'Opened app settings.',
      openedExternalSurface: true,
    );
  }

  Future<AppPermissionActionOutcome> openLocationSettings() async {
    final beforeSnapshot = _permissionSnapshot();
    final opened = await context.platformBridgeService.openLocationSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть системные настройки геолокации.',
        tone: FlashTone.danger,
      );
      return _finishOutcome(
        permissionId: 'settings.location',
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.failed,
        message: 'Failed to open location settings.',
      );
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки геолокации открыты.',
      ),
    );
    return _finishOutcome(
      permissionId: 'settings.location',
      beforeSnapshot: beforeSnapshot,
      status: AppPermissionActionOutcomeStatus.openedSettings,
      message: 'Opened location settings.',
      openedExternalSurface: true,
    );
  }

  Future<AppPermissionActionOutcome> openHealthConnectSettings() async {
    final beforeSnapshot = _permissionSnapshot();
    final opened =
        await context.platformBridgeService.openHealthConnectSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть экран Health Connect.',
        tone: FlashTone.danger,
      );
      return _finishOutcome(
        permissionId: 'settings.health_connect',
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.failed,
        message: 'Failed to open Health Connect settings.',
      );
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Экран Health Connect открыт.',
      ),
    );
    return _finishOutcome(
      permissionId: 'settings.health_connect',
      beforeSnapshot: beforeSnapshot,
      status: AppPermissionActionOutcomeStatus.openedSettings,
      message: 'Opened Health Connect settings.',
      openedExternalSurface: true,
    );
  }

  Future<AppPermissionActionOutcome> openHealthConnectManageAccess() async {
    final beforeSnapshot = _permissionSnapshot();
    final opened =
        await context.platformBridgeService.openHealthConnectManageAccess();
    if (!opened) {
      context.commit(
        'Не удалось открыть Manage access для Health Connect.',
        tone: FlashTone.danger,
      );
      return _finishOutcome(
        permissionId: 'settings.health_connect_manage_access',
        beforeSnapshot: beforeSnapshot,
        status: AppPermissionActionOutcomeStatus.failed,
        message: 'Failed to open Health Connect Manage access.',
      );
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Manage access для Health Connect открыт.',
      ),
    );
    return _finishOutcome(
      permissionId: 'settings.health_connect_manage_access',
      beforeSnapshot: beforeSnapshot,
      status: AppPermissionActionOutcomeStatus.openedSettings,
      message: 'Opened Health Connect Manage access.',
      openedExternalSurface: true,
    );
  }

  AppPermissionActionOutcome _finishOutcome({
    required String permissionId,
    required Map<String, bool> beforeSnapshot,
    required AppPermissionActionOutcomeStatus status,
    required String message,
    bool openedExternalSurface = false,
  }) {
    final afterSnapshot = _permissionSnapshot();
    final beforeGranted = beforeSnapshot[permissionId] ?? false;
    final afterGranted = afterSnapshot[permissionId] ?? false;
    final remaining = _remainingAttentionPermissions();
    final outcome = AppPermissionActionOutcome(
      permissionId: permissionId,
      status: status,
      message: message,
      openedExternalSurface: openedExternalSurface,
      changed: beforeGranted != afterGranted,
      beforeGranted: beforeGranted,
      afterGranted: afterGranted,
      remainingPermissionIds:
          remaining.map((item) => item.definition.id).toList(growable: false),
      remainingPermissionTitles: remaining
          .map((item) => item.definition.title)
          .toList(growable: false),
    );
    _logOutcome(outcome);
    return outcome;
  }

  Map<String, bool> _permissionSnapshot() {
    return <String, bool>{
      for (final permission in currentFlowPermissions())
        permission.definition.id: permission.granted,
    };
  }

  List<AppPermissionState> _remainingAttentionPermissions() {
    return currentFlowPermissions()
        .where(_permissionNeedsAttentionForFlow)
        .toList(growable: false);
  }

  bool _permissionNeedsAttentionForFlow(AppPermissionState permission) {
    final permissionId = permission.definition.id;
    if (permissionId == 'android.health_connect') {
      if (_platformRuntime.healthConnectManualPermissionMode ||
          !_platformRuntime.healthConnectPermissionRequestAvailable) {
        return false;
      }
      return permission.status != AppPermissionStatus.granted;
    }
    if (permissionId == 'android.background_location') {
      return !permission.granted;
    }
    if (permissionId == 'android.apk_install') {
      return !permission.granted;
    }
    return permission.isBlocking;
  }

  void _logOutcome(AppPermissionActionOutcome outcome) {
    final remaining = outcome.remainingPermissionIds.isEmpty
        ? 'none'
        : outcome.remainingPermissionIds.join(', ');
    runtimeLog(
      'perm',
      'Action result: permission=${outcome.permissionId}, status=${outcome.status.name}, changed=${outcome.changed}, before=${outcome.beforeGranted}, after=${outcome.afterGranted}, external=${outcome.openedExternalSurface}, remaining=$remaining. ${outcome.message}',
    );
    if (!outcome.changed &&
        !outcome.openedExternalSurface &&
        outcome.status != AppPermissionActionOutcomeStatus.refreshed) {
      runtimeLog(
        'perm',
        'Suspicious no-op: permission=${outcome.permissionId}, status=${outcome.status.name}, before=${outcome.beforeGranted}, after=${outcome.afterGranted}.',
      );
    }
  }

  List<String> _permissionIdsForPermissionController() {
    final flowIds = requiredPermissionIdsForCurrentFlow();
    if (kIsWeb) {
      return flowIds;
    }

    final platformPrefix = context.readCurrentPlatform() == DebugPlatform.ios
        ? 'ios.'
        : 'android.';
    final platformIds = context.deviceLab.permissions
        .where((item) => item.id.startsWith(platformPrefix))
        .map((item) => item.id)
        .toList(growable: false);

    return <String>[
      ...flowIds,
      ...platformIds.where((item) => !flowIds.contains(item)),
    ];
  }

  List<String> _webPermissionIdsForCurrentFlow() {
    final browserNotificationsSupported =
        context.readPermissionGrants()['web.notifications.supported'] != false;
    return <String>[
      if (browserNotificationsSupported) 'web.notifications',
      'web.location',
    ];
  }

  String _healthConnectMissingLabels() {
    if (_platformRuntime.missingHealthConnectPermissions.isEmpty) {
      return '';
    }
    return _platformRuntime.missingHealthConnectPermissions
        .map(_formatHealthConnectPermission)
        .join(', ');
  }

  String _formatHealthConnectPermission(String permissionId) {
    if (permissionId.endsWith('READ_HEART_RATE')) {
      return 'heart rate';
    }
    if (permissionId.endsWith('READ_OXYGEN_SATURATION')) {
      return 'SpO2';
    }
    if (permissionId.endsWith('READ_STEPS')) {
      return 'steps';
    }
    if (permissionId.endsWith('READ_ACTIVE_CALORIES_BURNED')) {
      return 'active calories';
    }
    if (permissionId.endsWith('READ_TOTAL_CALORIES_BURNED')) {
      return 'total calories';
    }
    if (permissionId.endsWith('READ_HEALTH_DATA_IN_BACKGROUND')) {
      return 'background health read';
    }
    return permissionId;
  }
}
