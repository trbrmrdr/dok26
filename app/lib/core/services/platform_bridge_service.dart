import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/platform_bridge_models.dart';

class PlatformBridgeService {
  const PlatformBridgeService();

  static const MethodChannel _channel =
      MethodChannel('watch_guard_flutter/device_scan');

  Future<PlatformRuntimeSnapshot> inspectRuntime() async {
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
        'inspectRuntime',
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
      return inspectRuntime();
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'requestRuntimePermission',
        <String, dynamic>{'permissionId': permissionId},
      );
      return PlatformRuntimeSnapshot.fromMap(result ?? <String, dynamic>{});
    } on PlatformException {
      return inspectRuntime();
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
      return await _channel.invokeMethod<bool>('stopBackgroundRuntime') ?? false;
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
}
