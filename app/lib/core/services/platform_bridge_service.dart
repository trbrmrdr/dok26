import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/platform_bridge_models.dart';

class PlatformBridgeService {
  const PlatformBridgeService();

  static const MethodChannel _channel =
      MethodChannel('watch_guard_flutter/device_scan');

  Future<PlatformRuntimeSnapshot> inspectRuntime({
    bool resolveHealthConnectPermissions = false,
  }) async {
    if (kIsWeb) {
      return PlatformRuntimeSnapshot.fallback(platform: 'web');
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return PlatformRuntimeSnapshot.fallback(
        platform: defaultTargetPlatform.name,
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        resolveHealthConnectPermissions
            ? 'inspectRuntime'
            : 'inspectRuntimeLightweight',
      );
      return PlatformRuntimeSnapshot.fromMap(result ?? <String, dynamic>{});
    } on PlatformException {
      return PlatformRuntimeSnapshot.fallback(platform: 'android');
    }
  }

  Future<PlatformRuntimeSnapshot> requestRuntimePermission(
    String permissionId,
  ) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return inspectRuntime(resolveHealthConnectPermissions: true);
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'requestRuntimePermission',
        <String, dynamic>{'permissionId': permissionId},
      );
      return PlatformRuntimeSnapshot.fromMap(result ?? <String, dynamic>{});
    } on PlatformException {
      return inspectRuntime(resolveHealthConnectPermissions: true);
    }
  }

  Future<BootRecoverySignal> consumeBootRecoverySignal() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return BootRecoverySignal.none();
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'consumeBootRecoverySignal',
      );
      return BootRecoverySignal.fromMap(result ?? <String, dynamic>{});
    } on PlatformException {
      return BootRecoverySignal.none();
    }
  }

  Future<PlatformRuntimeSnapshot> startBackgroundRuntime({
    String reason = 'flutter',
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return inspectRuntime();
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'startBackgroundRuntime',
        <String, dynamic>{'reason': reason},
      );
      return PlatformRuntimeSnapshot.fromMap(result ?? <String, dynamic>{});
    } on PlatformException {
      return inspectRuntime();
    }
  }

  Future<bool> stopBackgroundRuntime() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>('stopBackgroundRuntime') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openAppSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>('openAppSettings') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openInstallUnknownAppsSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'openInstallUnknownAppsSettings',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openDownloadedApkInstaller({
    required String fileName,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'openDownloadedApkInstaller',
            <String, dynamic>{'fileName': fileName},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> hasDownloadedApk({
    required String fileName,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'hasDownloadedApk',
            <String, dynamic>{'fileName': fileName},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> deleteDownloadedApk({
    required String fileName,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'deleteDownloadedApk',
            <String, dynamic>{'fileName': fileName},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openLocationSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>('openLocationSettings') ?? false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openHealthConnectSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>('openHealthConnectSettings') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> openHealthConnectManageAccess() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'openHealthConnectManageAccess',
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'showLocalNotification',
            <String, dynamic>{
              'title': title,
              'body': body,
              if (notificationId != null) 'notificationId': notificationId,
            },
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> showProgressNotification({
    required String title,
    required String body,
    required int notificationId,
    required int progress,
    bool indeterminate = false,
    bool ongoing = true,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'showProgressNotification',
            <String, dynamic>{
              'title': title,
              'body': body,
              'notificationId': notificationId,
              'progress': progress,
              'indeterminate': indeterminate,
              'ongoing': ongoing,
            },
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<bool> cancelNotification({
    required int notificationId,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>(
            'cancelNotification',
            <String, dynamic>{'notificationId': notificationId},
          ) ??
          false;
    } on PlatformException {
      return false;
    }
  }
}
