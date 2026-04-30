import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/discovered_device.dart';

class ZeppAppSdkService {
  const ZeppAppSdkService();

  static const MethodChannel _channel =
      MethodChannel('watch_guard_flutter/zepp_app_sdk');

  Future<DeviceMetricsResult> collectLatest({
    required String deviceId,
    required String watchModel,
    int timeoutMs = 8000,
    int maxLookbackHours = 24,
  }) async {
    if (kIsWeb) {
      return _unsupported(
          'Web-версия не может читать данные через Zepp App SDK.');
    }

    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'collectLatest',
        <String, dynamic>{
          'deviceId': deviceId,
          'watchModel': watchModel,
          'timeoutMs': timeoutMs,
          'maxLookbackHours': maxLookbackHours,
        },
      );
      return DeviceMetricsResult.fromMap(result ?? <String, dynamic>{});
    } on MissingPluginException {
      return _unsupported(
        'Zepp App SDK native bridge ещё не подключён для этой сборки.',
      );
    } on PlatformException catch (error) {
      return DeviceMetricsResult.error(
        error.message ?? 'Zepp App SDK collector завершился с ошибкой.',
      );
    } catch (error) {
      return DeviceMetricsResult.error(
        'Zepp App SDK collector не удалось запустить: $error',
      );
    }
  }

  DeviceMetricsResult _unsupported(String message) =>
      DeviceMetricsResult.fromMap(<String, dynamic>{
        'status': 'unsupported',
        'message': message,
      });
}
