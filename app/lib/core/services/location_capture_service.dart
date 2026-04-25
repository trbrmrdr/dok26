import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../models/forms.dart';

enum LocationCaptureStatus {
  ok,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unsupported,
  error,
}

class CapturedLocationPoint {
  const CapturedLocationPoint({
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.measuredAtIso,
    required this.provider,
  });

  final double latitude;
  final double longitude;
  final double accuracyM;
  final String measuredAtIso;
  final String provider;

  String get coordinateLabel =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}

class LocationCaptureResult {
  const LocationCaptureResult({
    required this.status,
    required this.message,
    required this.point,
    required this.permissionGranted,
    required this.backgroundGranted,
    required this.serviceEnabled,
    required this.meetsAccuracyTarget,
  });

  final LocationCaptureStatus status;
  final String message;
  final CapturedLocationPoint? point;
  final bool permissionGranted;
  final bool backgroundGranted;
  final bool serviceEnabled;
  final bool meetsAccuracyTarget;

  bool get isSuccess => status == LocationCaptureStatus.ok && point != null;
}

class LocationAccessSnapshot {
  const LocationAccessSnapshot({
    required this.serviceEnabled,
    required this.permissionGranted,
    required this.backgroundGranted,
    required this.deniedForever,
  });

  final bool serviceEnabled;
  final bool permissionGranted;
  final bool backgroundGranted;
  final bool deniedForever;
}

class LocationCaptureService {
  const LocationCaptureService();

  Future<LocationAccessSnapshot> inspectAccess() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    final permission = await _inspectPermission();
    final permissionGranted = permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
    return LocationAccessSnapshot(
      serviceEnabled: serviceEnabled,
      permissionGranted: permissionGranted,
      backgroundGranted:
          kIsWeb ? permissionGranted : permission == LocationPermission.always,
      deniedForever: permission == LocationPermission.deniedForever && !kIsWeb,
    );
  }

  Future<LocationCaptureResult> captureCurrentPosition(
    AppSettings settings, {
    bool requestPermissionIfNeeded = true,
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return const LocationCaptureResult(
        status: LocationCaptureStatus.serviceDisabled,
        message: kIsWeb
            ? 'Браузер не получил доступ к геолокации устройства. Включи location services и повтори захват.'
            : 'Служба геолокации выключена. Включи GPS на телефоне и повтори захват.',
        point: null,
        permissionGranted: false,
        backgroundGranted: false,
        serviceEnabled: false,
        meetsAccuracyTarget: false,
      );
    }

    var permission = await _inspectPermission();
    if (_shouldRequestPermission(permission, requestPermissionIfNeeded)) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine) {
      return const LocationCaptureResult(
        status: LocationCaptureStatus.permissionDenied,
        message: kIsWeb
            ? 'Браузер не дал доступ к геолокации. Разреши location для сайта и повтори захват.'
            : 'Android не дал доступ к геолокации. Выдай permission и повтори захват.',
        point: null,
        permissionGranted: false,
        backgroundGranted: false,
        serviceEnabled: true,
        meetsAccuracyTarget: false,
      );
    }

    if (permission == LocationPermission.deniedForever && !kIsWeb) {
      return const LocationCaptureResult(
        status: LocationCaptureStatus.permissionDeniedForever,
        message:
            'Android заблокировал геолокацию навсегда. Открой системные настройки приложения и выдай доступ вручную.',
        point: null,
        permissionGranted: false,
        backgroundGranted: false,
        serviceEnabled: true,
        meetsAccuracyTarget: false,
      );
    }

    try {
      final desiredAccuracy = settings.gpsAccuracyTargetM <= 100
          ? LocationAccuracy.high
          : settings.gpsAccuracyTargetM <= 200
              ? LocationAccuracy.medium
              : LocationAccuracy.low;
      final locationSettings = LocationSettings(
        accuracy: desiredAccuracy,
        timeLimit: const Duration(seconds: 15),
      );
      final position = await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );
      final measuredAt = position.timestamp.toUtc();
      final point = CapturedLocationPoint(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracyM: position.accuracy,
        measuredAtIso: measuredAt.toIso8601String(),
        provider: kIsWeb ? 'browser_geolocation' : 'geolocator',
      );
      final isBackgroundGranted =
          kIsWeb ? true : permission == LocationPermission.always;
      final meetsAccuracyTarget =
          position.accuracy <= settings.gpsAccuracyTargetM;
      final message = meetsAccuracyTarget
          ? kIsWeb
              ? 'Браузерная GPS-точка сохранена: ${point.coordinateLabel}, точность ${position.accuracy.toStringAsFixed(0)} м.'
              : 'GPS-точка сохранена: ${point.coordinateLabel}, точность ${position.accuracy.toStringAsFixed(0)} м.'
          : 'GPS-точка сохранена, но точность ${position.accuracy.toStringAsFixed(0)} м хуже целевой ${settings.gpsAccuracyTargetM} м. Нужен более частый retry.';
      return LocationCaptureResult(
        status: LocationCaptureStatus.ok,
        message: message,
        point: point,
        permissionGranted: true,
        backgroundGranted: isBackgroundGranted,
        serviceEnabled: true,
        meetsAccuracyTarget: meetsAccuracyTarget,
      );
    } catch (error) {
      return LocationCaptureResult(
        status: LocationCaptureStatus.error,
        message: kIsWeb
            ? 'Браузер не смог получить GPS-координаты. Для web нужен HTTPS и выданный location-доступ: $error'
            : 'Не удалось получить GPS-координаты: $error',
        point: null,
        permissionGranted: true,
        backgroundGranted:
            kIsWeb ? true : permission == LocationPermission.always,
        serviceEnabled: true,
        meetsAccuracyTarget: false,
      );
    }
  }

  Future<LocationPermission> _inspectPermission() async {
    try {
      return await Geolocator.checkPermission();
    } catch (_) {
      return LocationPermission.unableToDetermine;
    }
  }

  bool _shouldRequestPermission(
    LocationPermission permission,
    bool requestPermissionIfNeeded,
  ) {
    if (!requestPermissionIfNeeded) {
      return false;
    }
    return permission == LocationPermission.denied ||
        permission == LocationPermission.unableToDetermine;
  }
}
