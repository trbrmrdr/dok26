import 'package:geolocator/geolocator.dart';

import '../models/app_permission.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/platform_bridge_models.dart';
import '../runtime/runtime_log.dart';
import '../services/device_lab_service.dart';
import '../services/local_cache_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';

class PermissionsLayerContext {
  const PermissionsLayerContext({
    required this.deviceLab,
    required this.platformBridgeService,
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

  static Future<void> handlePermissionAction(
    PermissionsLayerContext context,
    String permissionId,
  ) =>
      _PermissionsLayerRuntime(context).handlePermissionAction(permissionId);

  static Future<void> openAppSettings(PermissionsLayerContext context) =>
      _PermissionsLayerRuntime(context).openAppSettings();

  static Future<void> openLocationSettings(PermissionsLayerContext context) =>
      _PermissionsLayerRuntime(context).openLocationSettings();

  static Future<void> openHealthConnectSettings(
    PermissionsLayerContext context,
  ) =>
      _PermissionsLayerRuntime(context).openHealthConnectSettings();

  static Future<void> openHealthConnectManageAccess(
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

      return AppPermissionState(
        definition: definition,
        status: AppPermissionStatus.granted,
        statusLabel: permissionId == 'android.health_connect' &&
                healthConnectMissingLabels.isNotEmpty
            ? 'частично'
            : 'дано',
        statusNote: permissionId == 'android.health_connect'
            ? healthConnectMissingLabels.isEmpty
                ? 'Read-доступы к Health Connect уже выданы: heart rate / SpO2 / steps.'
                : 'Health Connect подключён частично. Ещё не выданы: $healthConnectMissingLabels.'
            : 'Доступ уже выдан и сейчас учитывается в runtime.',
        actionLabel: permissionId == 'android.health_connect'
            ? (healthConnectMissingLabels.isNotEmpty
                ? 'Довыдать'
                : _platformRuntime.healthConnectManageAccessAvailable
                    ? 'Manage access'
                    : 'Открыть Health Connect')
            : 'Проверить',
        actionIntent: permissionId == 'android.health_connect'
            ? (healthConnectMissingLabels.isNotEmpty
                ? AppPermissionActionIntent.request
                : _platformRuntime.healthConnectManageAccessAvailable
                    ? AppPermissionActionIntent.openHealthConnectManageAccess
                    : AppPermissionActionIntent.openHealthConnectSettings)
            : AppPermissionActionIntent.refresh,
      );
    }

    switch (permissionId) {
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
                'Служба геолокации выключена на телефоне. Без неё нельзя собрать GPS и BLE discover будет ограничен.',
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
    if (context.readCurrentPlatform() == DebugPlatform.ios) {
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
      'android.location': locationAccess.permissionGranted,
      'android.background_location': locationAccess.backgroundGranted,
    };

    context.writePermissionGrants(nextPermissionGrants);
    runtimeLog(
      'perm',
      'Permission refresh: notifications=${runtime.notificationPermissionGranted}, bluetooth=${runtime.bluetoothPermissionGranted}, location=${locationAccess.permissionGranted}, backgroundLocation=${locationAccess.backgroundGranted}, healthConnect=${runtime.healthConnectPermissionsGranted}, healthConnectMissing=${runtime.missingHealthConnectPermissions}.',
    );

    if (notify) {
      context.notify();
    }
    await context.persistState();
  }

  Future<void> handlePermissionAction(String permissionId) async {
    await AppPrefsStore.markPermissionRequested(permissionId);

    if (permissionId == 'android.location' ||
        permissionId == 'android.background_location') {
      final accessBefore = await context.locationCaptureService.inspectAccess();
      context.writeLocationAccess(accessBefore);

      if (!accessBefore.serviceEnabled) {
        await refreshSystemPermissionState(notify: false);
        context.commit(
          'Служба геолокации выключена. Включи GPS в системных настройках и повтори действие.',
          tone: FlashTone.info,
        );
        context.restartGpsPolicyLoop();
        return;
      }

      final isBackgroundPermission =
          permissionId == 'android.background_location';
      final alreadyGranted = isBackgroundPermission
          ? accessBefore.backgroundGranted
          : accessBefore.permissionGranted;

      if (alreadyGranted) {
        await refreshSystemPermissionState(notify: false);
        runtimeLog(
          'perm',
          'Skipped location request for $permissionId because it is already granted.',
        );
        context.commit('Состояние геолокации проверено.');
        context.restartGpsPolicyLoop();
        return;
      }

      if (accessBefore.deniedForever) {
        await refreshSystemPermissionState(notify: false);
        context.commit(
          'Android больше не показывает этот доступ автоматически. Открой настройки приложения и включи геолокацию вручную.',
          tone: FlashTone.info,
        );
        context.restartGpsPolicyLoop();
        return;
      }

      if (isBackgroundPermission) {
        await context.platformBridgeService.openAppSettings();
        await refreshSystemPermissionState(notify: false);
        context.commit(
          'Android 11+ не выдаёт фоновую геолокацию из обычного диалога. В настройках приложения открой "Разрешения" -> "Геопозиция" и выбери "Разрешать всегда".',
          tone: FlashTone.info,
        );
        context.restartGpsPolicyLoop();
        return;
      }

      await Geolocator.requestPermission();
      await refreshSystemPermissionState(notify: false);
      final grantedNow = isBackgroundPermission
          ? context.readLocationAccess().backgroundGranted
          : context.readLocationAccess().permissionGranted;
      context.commit(
        grantedNow
            ? isBackgroundPermission
                ? 'Фоновая геолокация обновлена.'
                : 'Доступ к геолокации обновлён.'
            : context.readLocationAccess().deniedForever
                ? 'Android перевёл геолокацию в ручной режим. Дальше доступ нужно включать через настройки приложения.'
                : isBackgroundPermission
                    ? 'Фоновая геолокация пока не выдана. Повтори запрос или включи её вручную в настройках приложения.'
                    : 'Геолокация пока не выдана. Повтори запрос или включи её вручную в настройках приложения.',
        tone: grantedNow ? FlashTone.success : FlashTone.info,
      );
      context.restartGpsPolicyLoop();
      return;
    }

    if (permissionId == 'android.bluetooth' ||
        permissionId == 'android.activity' ||
        permissionId == 'android.body_sensors' ||
        permissionId == 'android.health_connect' ||
        permissionId == 'android.notifications') {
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
      final granted = isPermissionGranted(permissionId);
      context.commit(
        granted
            ? permissionId == 'android.health_connect'
                ? 'Доступ к Health Connect обновлён.'
                : 'Системный доступ обновлён.'
            : permissionId == 'android.health_connect'
                ? 'Read-доступ к Health Connect пока не выдан. Если системный диалог не помог, открой Health Connect и проверь Manage access.'
                : 'Системный доступ не выдан. Если Android больше не показывает диалог, открой настройки приложения и включи его вручную.',
        tone: granted ? FlashTone.success : FlashTone.info,
      );
      return;
    }

    await refreshSystemPermissionState(notify: false);
    context.commit(
      'Для "$permissionId" автоматический runtime-bridge ещё не подключён. Сейчас доступ можно только проверить вручную.',
      tone: FlashTone.info,
    );
  }

  Future<void> openAppSettings() async {
    final opened = await context.platformBridgeService.openAppSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть системные настройки приложения.',
        tone: FlashTone.danger,
      );
      return;
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки приложения открыты.',
      ),
    );
  }

  Future<void> openLocationSettings() async {
    final opened = await context.platformBridgeService.openLocationSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть системные настройки геолокации.',
        tone: FlashTone.danger,
      );
      return;
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Системные настройки геолокации открыты.',
      ),
    );
  }

  Future<void> openHealthConnectSettings() async {
    final opened =
        await context.platformBridgeService.openHealthConnectSettings();
    if (!opened) {
      context.commit(
        'Не удалось открыть экран Health Connect.',
        tone: FlashTone.danger,
      );
      return;
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Экран Health Connect открыт.',
      ),
    );
  }

  Future<void> openHealthConnectManageAccess() async {
    final opened =
        await context.platformBridgeService.openHealthConnectManageAccess();
    if (!opened) {
      context.commit(
        'Не удалось открыть Manage access для Health Connect.',
        tone: FlashTone.danger,
      );
      return;
    }
    context.setFlash(
      const FlashMessage(
        tone: FlashTone.info,
        text: 'Manage access для Health Connect открыт.',
      ),
    );
  }

  List<String> _permissionIdsForPermissionController() {
    final flowIds = requiredPermissionIdsForCurrentFlow();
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
