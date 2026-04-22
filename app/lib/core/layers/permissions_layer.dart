import 'package:geolocator/geolocator.dart';

import '../models/app_permission.dart';
import '../models/device_debug.dart';
import '../models/flash_message.dart';
import '../models/platform_bridge_models.dart';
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
  ) => _PermissionsLayerRuntime(context).isPermissionGranted(permissionId);

  static AppPermissionState permissionStateForId(
    PermissionsLayerContext context,
    String permissionId,
  ) => _PermissionsLayerRuntime(context).permissionStateForId(permissionId);

  static List<AppPermissionState> permissionsForWatch(
    PermissionsLayerContext context,
    DebugWatchDevice watch,
  ) => _PermissionsLayerRuntime(context).permissionsForWatch(watch);

  static List<String> requiredPermissionIdsForCurrentFlow(
    PermissionsLayerContext context,
  ) => _PermissionsLayerRuntime(context).requiredPermissionIdsForCurrentFlow();

  static List<AppPermissionState> currentFlowPermissions(
    PermissionsLayerContext context,
  ) => _PermissionsLayerRuntime(context).currentFlowPermissions();

  static List<AppPermissionState> blockingPermissions(
    PermissionsLayerContext context,
  ) => _PermissionsLayerRuntime(context).blockingPermissions();

  static Future<void> refreshSystemPermissionState(
    PermissionsLayerContext context, {
    bool notify = true,
  }) => _PermissionsLayerRuntime(context).refreshSystemPermissionState(
        notify: notify,
      );

  static Future<void> handlePermissionAction(
    PermissionsLayerContext context,
    String permissionId,
  ) => _PermissionsLayerRuntime(context).handlePermissionAction(permissionId);

  static Future<void> openAppSettings(PermissionsLayerContext context) =>
      _PermissionsLayerRuntime(context).openAppSettings();

  static Future<void> openLocationSettings(PermissionsLayerContext context) =>
      _PermissionsLayerRuntime(context).openLocationSettings();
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

    if (isPermissionGranted(permissionId)) {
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
        statusLabel: 'дано',
        statusNote: 'Доступ уже выдан и сейчас учитывается в runtime.',
        actionLabel: 'Проверить',
        actionIntent: AppPermissionActionIntent.refresh,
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
    return requiredPermissionIdsForCurrentFlow()
        .map(permissionStateForId)
        .toList(growable: false);
  }

  List<AppPermissionState> blockingPermissions() {
    return currentFlowPermissions().where((item) => item.isBlocking).toList();
  }

  Future<void> refreshSystemPermissionState({bool notify = true}) async {
    final runtime = await context.platformBridgeService.inspectRuntime();
    final locationAccess = await context.locationCaptureService.inspectAccess();

    context.writePlatformRuntime(runtime);
    context.writeLocationAccess(locationAccess);

    final nextPermissionGrants = <String, bool>{
      ...context.deviceLab.defaultPermissionGrants,
      ...context.readPermissionGrants(),
      'android.bluetooth': runtime.bluetoothPermissionGranted,
      'android.body_sensors': runtime.bodySensorsPermissionGranted,
      'android.notifications': runtime.notificationPermissionGranted,
      'android.location': locationAccess.permissionGranted,
      'android.background_location': locationAccess.backgroundGranted,
    };

    context.writePermissionGrants(nextPermissionGrants);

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
        permissionId == 'android.body_sensors' ||
        permissionId == 'android.notifications') {
      if (!isPermissionGranted(permissionId)) {
        context.writePlatformRuntime(
          await context.platformBridgeService.requestRuntimePermission(
            permissionId,
          ),
        );
      } else {
        context.writePlatformRuntime(
          await context.platformBridgeService.inspectRuntime(),
        );
      }

      await refreshSystemPermissionState(notify: false);
      final granted = isPermissionGranted(permissionId);
      context.commit(
        granted
            ? 'Системный доступ обновлён.'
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
}
