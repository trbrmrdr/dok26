class PlatformRuntimeSnapshot {
  const PlatformRuntimeSnapshot({
    required this.platform,
    required this.bluetoothEnabled,
    required this.bluetoothPermissionGranted,
    required this.bodySensorsPermissionGranted,
    required this.healthConnectAvailable,
    required this.healthConnectInstalled,
    required this.healthConnectSettingsAvailable,
    required this.notificationsEnabled,
    required this.notificationPermissionGranted,
    required this.missingBlePermissions,
    required this.runtimeServiceActive,
    required this.runtimeServiceStartedAtIso,
    required this.runtimeServiceHeartbeatAtIso,
    required this.runtimeServiceReason,
  });

  final String platform;
  final bool bluetoothEnabled;
  final bool bluetoothPermissionGranted;
  final bool bodySensorsPermissionGranted;
  final bool healthConnectAvailable;
  final bool healthConnectInstalled;
  final bool healthConnectSettingsAvailable;
  final bool notificationsEnabled;
  final bool notificationPermissionGranted;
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
      bluetoothEnabled: false,
      bluetoothPermissionGranted: false,
      bodySensorsPermissionGranted: false,
      healthConnectAvailable: false,
      healthConnectInstalled: false,
      healthConnectSettingsAvailable: false,
      notificationsEnabled: false,
      notificationPermissionGranted: false,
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
      bluetoothEnabled: map['bluetoothEnabled'] == true,
      bluetoothPermissionGranted: map['bluetoothPermissionGranted'] == true,
      bodySensorsPermissionGranted: map['bodySensorsPermissionGranted'] == true,
      healthConnectAvailable: map['healthConnectAvailable'] == true,
      healthConnectInstalled: map['healthConnectInstalled'] == true,
      healthConnectSettingsAvailable:
          map['healthConnectSettingsAvailable'] == true,
      notificationsEnabled: map['notificationsEnabled'] == true,
      notificationPermissionGranted:
          map['notificationPermissionGranted'] == true,
      missingBlePermissions:
          ((map['missingBlePermissions'] as List<dynamic>? ?? <dynamic>[])
                  .map((item) => item.toString()))
              .toList(growable: false),
      runtimeServiceActive: map['runtimeServiceActive'] == true,
      runtimeServiceStartedAtIso: map['runtimeServiceStartedAtIso'] as String?,
      runtimeServiceHeartbeatAtIso:
          map['runtimeServiceHeartbeatAtIso'] as String?,
      runtimeServiceReason: map['runtimeServiceReason'] as String?,
    );
  }
}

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
