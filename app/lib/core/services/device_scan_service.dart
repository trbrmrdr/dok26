import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/discovered_device.dart';

class DeviceScanService {
  const DeviceScanService();

  static const MethodChannel _channel =
      MethodChannel('watch_guard_flutter/device_scan');

  Future<DeviceScanResult> scanNearbyDevices({int timeoutMs = 8000}) async {
    if (kIsWeb) {
      return DeviceScanResult.unsupported(
        'Web-версия не может сканировать BLE-устройства рядом.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DeviceScanResult.unsupported(
        'Реальный BLE-скан пока реализован только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'scanBleDevices',
        <String, dynamic>{'timeoutMs': timeoutMs},
      );
      return DeviceScanResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DeviceScanResult.error(
        error.message ?? 'BLE-скан завершился с ошибкой платформы.',
      );
    } catch (error) {
      return DeviceScanResult.error('BLE-скан не удалось запустить: $error');
    }
  }

  Future<bool> openBluetoothSettings() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return false;
    }

    try {
      return await _channel.invokeMethod<bool>('openBluetoothSettings') ??
          false;
    } on PlatformException {
      return false;
    }
  }

  Future<DiscoveredDevice?> probeBleDevice(String address) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return null;
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'probeBleDevice',
        <String, dynamic>{'address': address},
      );
      if (result == null || result.isEmpty) {
        return null;
      }
      return DiscoveredDevice.fromMap(result);
    } on PlatformException {
      return null;
    }
  }

  Future<DevicePairResult> pairBleDevice(
    String address, {
    int timeoutMs = 15000,
  }) async {
    if (kIsWeb) {
      return DevicePairResult.error(
        'Web-версия не умеет выполнять BLE pairing.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DevicePairResult.error(
        'Реальный BLE pairing пока реализован только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pairBleDevice',
        <String, dynamic>{
          'address': address,
          'timeoutMs': timeoutMs,
        },
      );
      return DevicePairResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DevicePairResult.error(
        error.message ?? 'BLE pairing завершился с ошибкой платформы.',
      );
    } catch (error) {
      return DevicePairResult.error('BLE pairing не удалось запустить: $error');
    }
  }

  Future<DeviceSessionResult> openBleSession(
    String address, {
    int timeoutMs = 20000,
  }) async {
    if (kIsWeb) {
      return DeviceSessionResult.error(
        'Web-версия не умеет открывать BLE GATT-сессию.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DeviceSessionResult.error(
        'Реальная BLE GATT-сессия пока реализована только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'openBleSession',
        <String, dynamic>{
          'address': address,
          'timeoutMs': timeoutMs,
        },
      );
      return DeviceSessionResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DeviceSessionResult.error(
        error.message ?? 'BLE GATT-сессия завершилась с ошибкой платформы.',
      );
    } catch (error) {
      return DeviceSessionResult.error(
        'BLE GATT-сессию не удалось запустить: $error',
      );
    }
  }

  Future<DeviceMetricsResult> collectBleMetrics(
    String address, {
    int timeoutMs = 12000,
  }) async {
    if (kIsWeb) {
      return DeviceMetricsResult.error(
        'Web-версия не умеет читать BLE/GATT metrics.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DeviceMetricsResult.error(
        'Реальный BLE metrics bridge пока реализован только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'collectBleMetrics',
        <String, dynamic>{
          'address': address,
          'timeoutMs': timeoutMs,
        },
      );
      return DeviceMetricsResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DeviceMetricsResult.error(
        error.message ?? 'BLE metrics bridge завершился с ошибкой платформы.',
      );
    } catch (error) {
      return DeviceMetricsResult.error(
        'BLE metrics bridge не удалось запустить: $error',
      );
    }
  }

  Future<DeviceMetricsResult> collectHaylouFitCloudMetrics(
    String address, {
    int timeoutMs = 25000,
  }) async {
    if (kIsWeb) {
      return DeviceMetricsResult.error(
        'Web-версия не умеет читать Haylou/FitCloud SDK metrics.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DeviceMetricsResult.error(
        'Haylou/FitCloud SDK bridge пока реализован только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'collectHaylouFitCloudMetrics',
        <String, dynamic>{
          'address': address,
          'timeoutMs': timeoutMs,
        },
      );
      return DeviceMetricsResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DeviceMetricsResult.error(
        error.message ??
            'Haylou/FitCloud SDK bridge завершился с ошибкой платформы.',
      );
    } catch (error) {
      return DeviceMetricsResult.error(
        'Haylou/FitCloud SDK bridge не удалось запустить: $error',
      );
    }
  }

  Future<DeviceMetricsResult> collectSystemHealthMetrics({
    int timeoutMs = 6000,
    int maxLookbackHours = 3,
    bool expandLookback = false,
  }) async {
    if (kIsWeb) {
      return DeviceMetricsResult.error(
        'Web-версия не умеет читать системные health sensors.',
      );
    }

    if (defaultTargetPlatform != TargetPlatform.android) {
      return DeviceMetricsResult.error(
        'Реальный системный health collector пока реализован только для Android.',
      );
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'collectSystemHealthMetrics',
        <String, dynamic>{
          'timeoutMs': timeoutMs,
          'maxLookbackHours': maxLookbackHours,
          'expandLookback': expandLookback,
        },
      );
      return DeviceMetricsResult.fromMap(result ?? <String, dynamic>{});
    } on PlatformException catch (error) {
      return DeviceMetricsResult.error(
        error.message ??
            'Системный health collector завершился с ошибкой платформы.',
      );
    } catch (error) {
      return DeviceMetricsResult.error(
        'Системный health collector не удалось запустить: $error',
      );
    }
  }
}
