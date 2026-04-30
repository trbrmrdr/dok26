class PlatformRuntimeSnapshot {
  const PlatformRuntimeSnapshot({
    required this.platform,
    this.vendor = '',
    this.model = '',
    this.osVersion = '',
    this.appVersion = '',
    this.packageName = '',
    required this.bluetoothEnabled,
    required this.bluetoothPermissionGranted,
    required this.activityRecognitionPermissionGranted,
    required this.bodySensorsPermissionGranted,
    required this.healthConnectAvailable,
    required this.healthConnectInstalled,
    required this.healthConnectSettingsAvailable,
    required this.healthConnectManageAccessAvailable,
    required this.healthConnectPermissionsGranted,
    required this.healthConnectProviderUpdateRequired,
    required this.healthConnectPermissionRequestAvailable,
    required this.healthConnectManualPermissionMode,
    required this.healthConnectUnsupportedReason,
    required this.healthConnectRateLimitUntilIso,
    required this.missingHealthConnectPermissions,
    required this.notificationsEnabled,
    required this.notificationPermissionGranted,
    required this.apkInstallPermissionGranted,
    required this.missingBlePermissions,
    required this.runtimeServiceActive,
    required this.runtimeServiceStartedAtIso,
    required this.runtimeServiceHeartbeatAtIso,
    required this.runtimeServiceReason,
  });

  final String platform;
  final String vendor;
  final String model;
  final String osVersion;
  final String appVersion;
  final String packageName;
  final bool bluetoothEnabled;
  final bool bluetoothPermissionGranted;
  final bool activityRecognitionPermissionGranted;
  final bool bodySensorsPermissionGranted;
  final bool healthConnectAvailable;
  final bool healthConnectInstalled;
  final bool healthConnectSettingsAvailable;
  final bool healthConnectManageAccessAvailable;
  final bool healthConnectPermissionsGranted;
  final bool healthConnectProviderUpdateRequired;
  final bool healthConnectPermissionRequestAvailable;
  final bool healthConnectManualPermissionMode;
  final String? healthConnectUnsupportedReason;
  final String? healthConnectRateLimitUntilIso;
  final List<String> missingHealthConnectPermissions;
  final bool notificationsEnabled;
  final bool notificationPermissionGranted;
  final bool apkInstallPermissionGranted;
  final List<String> missingBlePermissions;
  final bool runtimeServiceActive;
  final String? runtimeServiceStartedAtIso;
  final String? runtimeServiceHeartbeatAtIso;
  final String? runtimeServiceReason;

  bool get isAndroid => platform == 'android';

  factory PlatformRuntimeSnapshot.fallback({
    String platform = 'unsupported',
  }) {
    return PlatformRuntimeSnapshot(
      platform: platform,
      vendor: '',
      model: '',
      osVersion: '',
      appVersion: '',
      packageName: '',
      bluetoothEnabled: false,
      bluetoothPermissionGranted: false,
      activityRecognitionPermissionGranted: false,
      bodySensorsPermissionGranted: false,
      healthConnectAvailable: false,
      healthConnectInstalled: false,
      healthConnectSettingsAvailable: false,
      healthConnectManageAccessAvailable: false,
      healthConnectPermissionsGranted: false,
      healthConnectProviderUpdateRequired: false,
      healthConnectPermissionRequestAvailable: false,
      healthConnectManualPermissionMode: false,
      healthConnectUnsupportedReason: null,
      healthConnectRateLimitUntilIso: null,
      missingHealthConnectPermissions: const <String>[],
      notificationsEnabled: false,
      notificationPermissionGranted: false,
      apkInstallPermissionGranted: false,
      missingBlePermissions: const <String>[],
      runtimeServiceActive: false,
      runtimeServiceStartedAtIso: null,
      runtimeServiceHeartbeatAtIso: null,
      runtimeServiceReason: null,
    );
  }

  factory PlatformRuntimeSnapshot.fromMap(Map<String, dynamic> map) {
    return PlatformRuntimeSnapshot(
      platform: map['platform'] as String? ?? 'unsupported',
      vendor: _textValue(map['vendor']),
      model: _textValue(map['model']),
      osVersion: _textValue(map['osVersion']),
      appVersion: _textValue(map['appVersion']),
      packageName: _textValue(map['packageName']),
      bluetoothEnabled: map['bluetoothEnabled'] == true,
      bluetoothPermissionGranted: map['bluetoothPermissionGranted'] == true,
      activityRecognitionPermissionGranted:
          map['activityRecognitionPermissionGranted'] == true,
      bodySensorsPermissionGranted: map['bodySensorsPermissionGranted'] == true,
      healthConnectAvailable: map['healthConnectAvailable'] == true,
      healthConnectInstalled: map['healthConnectInstalled'] == true,
      healthConnectSettingsAvailable:
          map['healthConnectSettingsAvailable'] == true,
      healthConnectManageAccessAvailable:
          map['healthConnectManageAccessAvailable'] == true,
      healthConnectPermissionsGranted:
          map['healthConnectPermissionsGranted'] == true,
      healthConnectProviderUpdateRequired:
          map['healthConnectProviderUpdateRequired'] == true,
      healthConnectPermissionRequestAvailable:
          map['healthConnectPermissionRequestAvailable'] == true,
      healthConnectManualPermissionMode:
          map['healthConnectManualPermissionMode'] == true,
      healthConnectUnsupportedReason:
          map['healthConnectUnsupportedReason'] as String?,
      healthConnectRateLimitUntilIso:
          map['healthConnectRateLimitUntilIso'] as String?,
      missingHealthConnectPermissions:
          ((map['missingHealthConnectPermissions'] as List<dynamic>? ??
                  <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
      notificationsEnabled: map['notificationsEnabled'] == true,
      notificationPermissionGranted:
          map['notificationPermissionGranted'] == true,
      apkInstallPermissionGranted: map['apkInstallPermissionGranted'] == true,
      missingBlePermissions:
          ((map['missingBlePermissions'] as List<dynamic>? ?? <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
      runtimeServiceActive: map['runtimeServiceActive'] == true,
      runtimeServiceStartedAtIso: map['runtimeServiceStartedAtIso'] as String?,
      runtimeServiceHeartbeatAtIso:
          map['runtimeServiceHeartbeatAtIso'] as String?,
      runtimeServiceReason: map['runtimeServiceReason'] as String?,
    );
  }
}

String _textValue(Object? value) => value?.toString().trim() ?? '';

class BootRecoverySignal {
  const BootRecoverySignal({
    required this.pending,
    required this.bootAtIso,
  });

  final bool pending;
  final String? bootAtIso;

  bool get hasTimestamp => bootAtIso != null && bootAtIso!.trim().isNotEmpty;

  factory BootRecoverySignal.none() {
    return const BootRecoverySignal(
      pending: false,
      bootAtIso: null,
    );
  }

  factory BootRecoverySignal.fromMap(Map<String, dynamic> map) {
    return BootRecoverySignal(
      pending: map['pending'] == true,
      bootAtIso: map['bootAtIso'] as String?,
    );
  }
}
