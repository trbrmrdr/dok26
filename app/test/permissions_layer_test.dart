import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_guard_flutter/core/layers/permissions_layer.dart';
import 'package:watch_guard_flutter/core/models/app_permission.dart';
import 'package:watch_guard_flutter/core/models/device_debug.dart';
import 'package:watch_guard_flutter/core/models/flash_message.dart';
import 'package:watch_guard_flutter/core/models/platform_bridge_models.dart';
import 'package:watch_guard_flutter/core/services/browser_notification_service.dart';
import 'package:watch_guard_flutter/core/services/device_lab_service.dart';
import 'package:watch_guard_flutter/core/services/location_capture_service.dart';
import 'package:watch_guard_flutter/core/services/platform_bridge_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Health Connect partial grant is not treated as fully granted', () {
    final harness = _PermissionHarness(
      grants: <String, bool>{'android.health_connect': true},
      runtime: _runtimeSnapshot(
        healthConnectPermissionsGranted: true,
        missingHealthConnectPermissions: const <String>[
          'android.permission.health.READ_STEPS',
        ],
      ),
    );

    final state = PermissionsLayer.permissionStateForId(
      harness.context,
      'android.health_connect',
    );

    expect(state.status, AppPermissionStatus.partial);
    expect(state.granted, isFalse);
    expect(state.actionIntent, AppPermissionActionIntent.request);
  });

  test('unsupported web notifications are represented as non-requestable', () {
    final harness = _PermissionHarness(
      grants: <String, bool>{'web.notifications.supported': false},
    );

    final state = PermissionsLayer.permissionStateForId(
      harness.context,
      'web.notifications',
    );

    expect(state.status, AppPermissionStatus.blocked);
    expect(state.actionIntent, AppPermissionActionIntent.refresh);
  });

  test('background location action reports settings handoff', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final harness = _PermissionHarness(
      grants: <String, bool>{
        'android.location': true,
        'android.background_location': false,
      },
      locationAccess: const LocationAccessSnapshot(
        serviceEnabled: true,
        permissionGranted: true,
        backgroundGranted: false,
        deniedForever: false,
      ),
      openAppSettingsResult: true,
    );

    final outcome = await PermissionsLayer.handlePermissionAction(
      harness.context,
      'android.background_location',
    );

    expect(outcome.status, AppPermissionActionOutcomeStatus.openedSettings);
    expect(outcome.openedExternalSurface, isTrue);
    expect(harness.openAppSettingsCalls, 1);
  });

  test('APK install permission reflects Android unknown-app setting', () {
    final missingHarness = _PermissionHarness(
      runtime: _runtimeSnapshot(apkInstallPermissionGranted: false),
    );

    final missingState = PermissionsLayer.permissionStateForId(
      missingHarness.context,
      'android.apk_install',
    );

    expect(missingState.status, AppPermissionStatus.needsSettings);
    expect(
      missingState.actionIntent,
      AppPermissionActionIntent.openInstallUnknownAppsSettings,
    );

    final grantedHarness = _PermissionHarness(
      grants: <String, bool>{'android.apk_install': true},
      runtime: _runtimeSnapshot(apkInstallPermissionGranted: true),
    );

    final grantedState = PermissionsLayer.permissionStateForId(
      grantedHarness.context,
      'android.apk_install',
    );

    expect(grantedState.status, AppPermissionStatus.granted);
  });
}

class _PermissionHarness {
  _PermissionHarness({
    Map<String, bool> grants = const <String, bool>{},
    PlatformRuntimeSnapshot? runtime,
    LocationAccessSnapshot? locationAccess,
    this.openAppSettingsResult = false,
  })  : _runtime = runtime ?? _runtimeSnapshot(),
        _locationAccess = locationAccess ??
            const LocationAccessSnapshot(
              serviceEnabled: true,
              permissionGranted: false,
              backgroundGranted: false,
              deniedForever: false,
            ),
        _grants = <String, bool>{
          ...const DeviceLabService().defaultPermissionGrants,
          ...grants,
        };

  PlatformRuntimeSnapshot _runtime;
  LocationAccessSnapshot _locationAccess;
  Map<String, bool> _grants;
  final bool openAppSettingsResult;
  int openAppSettingsCalls = 0;

  PermissionsLayerContext get context => PermissionsLayerContext(
        deviceLab: const DeviceLabService(),
        platformBridgeService: _FakePlatformBridgeService(
          readRuntime: () => _runtime,
          openAppSettingsHandler: () {
            openAppSettingsCalls += 1;
            return openAppSettingsResult;
          },
        ),
        browserNotificationService: const _FakeBrowserNotificationService(),
        locationCaptureService: _FakeLocationCaptureService(
          readAccess: () => _locationAccess,
        ),
        readCurrentPlatform: () => DebugPlatform.android,
        readSelectedAdapterId: () => 'vendor_sdk',
        readPlatformRuntime: () => _runtime,
        writePlatformRuntime: (next) => _runtime = next,
        readLocationAccess: () => _locationAccess,
        writeLocationAccess: (next) => _locationAccess = next,
        readPermissionGrants: () => _grants,
        writePermissionGrants: (next) => _grants = next,
        notify: () {},
        persistState: () async {},
        commit: (message, {tone = FlashTone.success}) {},
        setFlash: (_) {},
        restartGpsPolicyLoop: () {},
      );
}

class _FakePlatformBridgeService extends PlatformBridgeService {
  const _FakePlatformBridgeService({
    required this.readRuntime,
    required this.openAppSettingsHandler,
  });

  final PlatformRuntimeSnapshot Function() readRuntime;
  final bool Function() openAppSettingsHandler;

  @override
  Future<PlatformRuntimeSnapshot> inspectRuntime({
    bool resolveHealthConnectPermissions = false,
  }) async {
    return readRuntime();
  }

  @override
  Future<PlatformRuntimeSnapshot> requestRuntimePermission(
    String permissionId,
  ) async {
    return readRuntime();
  }

  @override
  Future<bool> openAppSettings() async {
    return openAppSettingsHandler();
  }
}

class _FakeLocationCaptureService extends LocationCaptureService {
  const _FakeLocationCaptureService({required this.readAccess});

  final LocationAccessSnapshot Function() readAccess;

  @override
  Future<LocationAccessSnapshot> inspectAccess() async {
    return readAccess();
  }
}

class _FakeBrowserNotificationService extends BrowserNotificationService {
  const _FakeBrowserNotificationService();

  @override
  Future<BrowserNotificationPermissionStatus> inspectPermission() async {
    return BrowserNotificationPermissionStatus.unsupported;
  }

  @override
  Future<BrowserNotificationPermissionStatus> requestPermission() async {
    return BrowserNotificationPermissionStatus.unsupported;
  }

  @override
  Future<bool> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  }) async {
    return false;
  }
}

PlatformRuntimeSnapshot _runtimeSnapshot({
  bool bluetoothEnabled = true,
  bool bluetoothPermissionGranted = false,
  bool activityRecognitionPermissionGranted = false,
  bool bodySensorsPermissionGranted = false,
  bool healthConnectAvailable = true,
  bool healthConnectInstalled = true,
  bool healthConnectSettingsAvailable = true,
  bool healthConnectManageAccessAvailable = true,
  bool healthConnectPermissionsGranted = false,
  bool healthConnectProviderUpdateRequired = false,
  List<String> missingHealthConnectPermissions = const <String>[],
  bool notificationsEnabled = true,
  bool notificationPermissionGranted = false,
  bool apkInstallPermissionGranted = false,
}) {
  return PlatformRuntimeSnapshot(
    platform: 'android',
    vendor: 'test',
    model: 'test-device',
    osVersion: 'test-os',
    appVersion: 'test-app',
    packageName: 'com.example.watch_guard_flutter',
    bluetoothEnabled: bluetoothEnabled,
    bluetoothPermissionGranted: bluetoothPermissionGranted,
    activityRecognitionPermissionGranted: activityRecognitionPermissionGranted,
    bodySensorsPermissionGranted: bodySensorsPermissionGranted,
    healthConnectAvailable: healthConnectAvailable,
    healthConnectInstalled: healthConnectInstalled,
    healthConnectSettingsAvailable: healthConnectSettingsAvailable,
    healthConnectManageAccessAvailable: healthConnectManageAccessAvailable,
    healthConnectPermissionRequestAvailable: true,
    healthConnectManualPermissionMode: false,
    healthConnectUnsupportedReason: null,
    healthConnectPermissionsGranted: healthConnectPermissionsGranted,
    healthConnectProviderUpdateRequired: healthConnectProviderUpdateRequired,
    healthConnectRateLimitUntilIso: null,
    missingHealthConnectPermissions: missingHealthConnectPermissions,
    notificationsEnabled: notificationsEnabled,
    notificationPermissionGranted: notificationPermissionGranted,
    apkInstallPermissionGranted: apkInstallPermissionGranted,
    missingBlePermissions: const <String>[],
    runtimeServiceActive: false,
    runtimeServiceStartedAtIso: null,
    runtimeServiceHeartbeatAtIso: null,
    runtimeServiceReason: null,
  );
}
