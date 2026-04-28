import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../layers/storage_layer.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import 'local_cache_service.dart';

class UploadRunResult {
  const UploadRunResult({
    required this.status,
    required this.message,
    required this.locationRows,
    required this.healthRows,
    required this.deviceStateRows,
  });

  final String status;
  final String message;
  final int locationRows;
  final int healthRows;
  final int deviceStateRows;

  bool get didUpload =>
      locationRows > 0 || healthRows > 0 || deviceStateRows > 0;
  bool get isSuccess => status == 'ok' || status == 'skipped';

  factory UploadRunResult.skipped(String message) => UploadRunResult(
        status: 'skipped',
        message: message,
        locationRows: 0,
        healthRows: 0,
        deviceStateRows: 0,
      );

  factory UploadRunResult.failed(String message) => UploadRunResult(
        status: 'failed',
        message: message,
        locationRows: 0,
        healthRows: 0,
        deviceStateRows: 0,
      );
}

class UploadService {
  UploadService._();

  static Future<UploadRunResult> uploadDueChunks({
    required StorageLayerContext storageContext,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    bool force = false,
  }) async {
    final settings = prefsState.settings;
    final serverBaseUrl = settings.serverBaseUrl.trim();
    if (!settings.uploadEnabled) {
      return UploadRunResult.skipped('Upload disabled by local settings.');
    }
    if (serverBaseUrl.isEmpty) {
      return UploadRunResult.skipped(
          'Server URL is empty; keeping local queue.');
    }

    final maxChunkSize = _bounded(settings.uploadMaxChunkSize, minValue: 1);
    final effectiveMaxChunkSize = min(30, maxChunkSize);
    final targetChunkSize = min(
      effectiveMaxChunkSize,
      _bounded(settings.uploadTargetChunkSize, minValue: 1),
    );

    try {
      final locations = await StorageLayer.loadPendingLocations(
        storageContext,
        limit: effectiveMaxChunkSize,
      );
      final vitals = await StorageLayer.loadPendingVitals(
        storageContext,
        limit: effectiveMaxChunkSize,
      );
      final metrics = await StorageLayer.loadPendingMetrics(
        storageContext,
        limit: effectiveMaxChunkSize,
      );
      final deviceStates = await StorageLayer.loadPendingDeviceStates(
        storageContext,
        limit: effectiveMaxChunkSize,
      );

      final locationDue = _isDue(
        locations,
        readIso: (item) => item.measuredAtIso,
        settings: settings,
        targetChunkSize: targetChunkSize,
        force: force,
      );
      final healthItems =
          _buildHealthItems(vitals, metrics, effectiveMaxChunkSize);
      final healthDue = _isDue(
        healthItems,
        readIso: (item) => item.measuredAtIso,
        settings: settings,
        targetChunkSize: targetChunkSize,
        force: force,
      );
      final deviceStateDue = _isDue(
        deviceStates,
        readIso: (item) => item.recordedAtIso,
        settings: settings,
        targetChunkSize: targetChunkSize,
        force: force,
      );

      if (!locationDue && !healthDue && !deviceStateDue) {
        return UploadRunResult.skipped('No chunk is due yet.');
      }

      final appInstallId = await AppPrefsStore.loadOrCreateAppInstallId();
      final stableDeviceKey = _stableDeviceKey(settings, appInstallId);
      final deviceKey = settings.serverDeviceKey.trim();
      final headers = _headers(settings);

      await _registerDevice(
        serverBaseUrl: serverBaseUrl,
        headers: headers,
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
        stableDeviceKey: stableDeviceKey,
        appInstallId: appInstallId,
        deviceKey: deviceKey,
      );

      var uploadedLocations = 0;
      var uploadedHealth = 0;
      var uploadedDeviceStates = 0;

      if (locationDue && locations.isNotEmpty) {
        final chunk =
            locations.take(effectiveMaxChunkSize).toList(growable: false);
        await _postJson(
          serverBaseUrl: serverBaseUrl,
          path: '/ingest/location-chunk',
          headers: headers,
          body: <String, Object?>{
            'stableDeviceKey': stableDeviceKey,
            if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
            'sourceAdapterId': _sourceAdapterId(chunk),
            'points': chunk.map(_locationPoint).toList(growable: false),
          },
        );
        await StorageLayer.markLocationsUploaded(
          storageContext,
          chunk.map((item) => item.id).toList(growable: false),
        );
        uploadedLocations = chunk.length;
      }

      if (healthDue && healthItems.isNotEmpty) {
        final chunk =
            healthItems.take(effectiveMaxChunkSize).toList(growable: false);
        await _postJson(
          serverBaseUrl: serverBaseUrl,
          path: '/ingest/health-chunk',
          headers: headers,
          body: <String, Object?>{
            'stableDeviceKey': stableDeviceKey,
            if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
            'sourceAdapterId': _healthSourceAdapterId(chunk),
            'samples': chunk.map((item) => item.sample).toList(growable: false),
          },
        );
        await StorageLayer.markVitalsUploaded(
          storageContext,
          chunk
              .where((item) => item.vitalId != null)
              .map((item) => item.vitalId!)
              .toList(growable: false),
        );
        await StorageLayer.markMetricsUploaded(
          storageContext,
          chunk
              .where((item) => item.metricId != null)
              .map((item) => item.metricId!)
              .toList(growable: false),
        );
        uploadedHealth = chunk.length;
      }

      if (deviceStateDue && deviceStates.isNotEmpty) {
        final chunk =
            deviceStates.take(effectiveMaxChunkSize).toList(growable: false);
        for (final state in chunk) {
          await _postJson(
            serverBaseUrl: serverBaseUrl,
            path: '/ingest/device-snapshot',
            headers: headers,
            body: _deviceSnapshotBody(
              stableDeviceKey: stableDeviceKey,
              deviceKey: deviceKey,
              prefsState: prefsState,
              deviceRuntime: deviceRuntime,
              state: state,
            ),
          );
        }
        await StorageLayer.markDeviceStatesUploaded(
          storageContext,
          chunk.map((item) => item.id).toList(growable: false),
        );
        uploadedDeviceStates = chunk.length;
      }

      return UploadRunResult(
        status: 'ok',
        message:
            'Uploaded location=$uploadedLocations health=$uploadedHealth device_state=$uploadedDeviceStates rows.',
        locationRows: uploadedLocations,
        healthRows: uploadedHealth,
        deviceStateRows: uploadedDeviceStates,
      );
    } catch (error) {
      return UploadRunResult.failed('Upload failed: $error');
    }
  }

  static bool _isDue<T>(
    List<T> records, {
    required String Function(T item) readIso,
    required AppSettings settings,
    required int targetChunkSize,
    required bool force,
  }) {
    if (records.isEmpty) {
      return false;
    }
    if (force || records.length >= targetChunkSize) {
      return true;
    }
    final oldest = DateTime.tryParse(readIso(records.first))?.toUtc();
    if (oldest == null) {
      return true;
    }
    final maxAgeMinutes = _bounded(
      settings.uploadMaxBatchAgeMinutes,
      minValue: 1,
    );
    return DateTime.now().toUtc().difference(oldest) >=
        Duration(minutes: maxAgeMinutes);
  }

  static Future<void> _registerDevice({
    required String serverBaseUrl,
    required Map<String, String> headers,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required String stableDeviceKey,
    required String appInstallId,
    required String deviceKey,
  }) {
    final binding = _activeDevice(deviceRuntime);
    final control = prefsState.controlForm;
    return _postJson(
      serverBaseUrl: serverBaseUrl,
      path: '/devices/register',
      headers: headers,
      body: <String, Object?>{
        'user': <String, Object?>{
          'externalUserKey': 'local:$stableDeviceKey',
          'displayName': control.fullName.trim().isEmpty
              ? 'Watch Guard user'
              : control.fullName.trim(),
          if (control.phone.trim().isNotEmpty) 'phone': control.phone.trim(),
        },
        'device': <String, Object?>{
          'stableDeviceKey': stableDeviceKey,
          'appInstallId': appInstallId,
          'clientDeviceId': binding?.deviceId,
          'deviceKind': 'phone',
          'platform': _platformName(),
          'label': binding?.watchModel ?? control.watchModel,
          'model': binding?.watchModel ?? control.watchModel,
          'capabilities': <String, Object?>{
            'gps': true,
            'healthChunks': true,
            'locationChunks': true,
            'adapter': binding?.adapterId ?? control.sourceType,
          },
          'permissionState': deviceRuntime.permissionGrants,
        },
        if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
      },
    );
  }

  static Future<void> _postJson({
    required String serverBaseUrl,
    required String path,
    required Map<String, String> headers,
    required Map<String, Object?> body,
  }) async {
    final response = await http
        .post(
          _apiUri(serverBaseUrl, path),
          headers: headers,
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'HTTP ${response.statusCode}: ${response.body}',
      );
    }
  }

  static Uri _apiUri(String serverBaseUrl, String path) {
    final cleanBase = serverBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final apiBase = cleanBase.endsWith('/api') ? cleanBase : '$cleanBase/api';
    return Uri.parse('$apiBase$path');
  }

  static Map<String, String> _headers(AppSettings settings) {
    final ingestKey = settings.serverIngestKey.trim();
    return <String, String>{
      'Content-Type': 'application/json',
      if (ingestKey.isNotEmpty) 'X-Watch-Guard-Key': ingestKey,
    };
  }

  static String _stableDeviceKey(AppSettings settings, String appInstallId) {
    final override = settings.serverStableDeviceKey.trim();
    if (override.isNotEmpty) {
      return override;
    }
    final safeInstallId =
        appInstallId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return 'wgdev_$safeInstallId';
  }

  static int _bounded(int value, {required int minValue}) {
    return value < minValue ? minValue : value;
  }

  static String _platformName() {
    if (kIsWeb) {
      return 'web';
    }
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  static DeviceBinding? _activeDevice(DeviceRuntimeState runtime) {
    final activeId = runtime.activeDeviceId;
    if (activeId != null && activeId.isNotEmpty) {
      for (final device in runtime.connectedDevices) {
        if (device.deviceId == activeId) {
          return device;
        }
      }
    }
    return runtime.deviceBinding ??
        (runtime.connectedDevices.isEmpty
            ? null
            : runtime.connectedDevices.first);
  }

  static String _sourceAdapterId(List<DeviceLocationRecord> records) {
    if (records.isEmpty) {
      return 'gps';
    }
    final first = records.first.sourceAdapterId.trim();
    if (first.isEmpty) {
      return 'gps';
    }
    final allSame = records.every((item) => item.sourceAdapterId == first);
    return allSame ? first : 'mixed_location';
  }

  static Map<String, Object?> _locationPoint(DeviceLocationRecord record) {
    return <String, Object?>{
      't': record.measuredAtIso,
      'lat': record.latitude,
      'lon': record.longitude,
      'acc': record.accuracyM,
      'p': record.provider,
    };
  }

  static Map<String, Object?> _deviceSnapshotBody({
    required String stableDeviceKey,
    required String deviceKey,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required DeviceStateRecord state,
  }) {
    final settings = prefsState.settings;
    return <String, Object?>{
      'stableDeviceKey': stableDeviceKey,
      if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
      'snapshotKey': state.id,
      'recordedAt': state.recordedAtIso,
      'runtimeState': <String, Object?>{
        'wardId': state.wardId,
        'deviceId': state.deviceId,
        'sourceAdapterId': state.sourceAdapterId,
        'isConnected': state.isConnected,
        'batteryPct': state.batteryPct,
        'syncState': state.syncState,
        'statusText': state.statusText,
        'gattServiceCount': state.gattServiceCount,
        'gattCharacteristicCount': state.gattCharacteristicCount,
        'selectedAdapterId': deviceRuntime.selectedAdapterId,
        'activeDeviceId': deviceRuntime.activeDeviceId,
      },
      'permissionState': deviceRuntime.permissionGrants,
      'locationState': <String, Object?>{
        'gpsIntervalMinutes': settings.gpsIntervalMinutes,
        'gpsAccuracyTargetM': settings.gpsAccuracyTargetM,
        'gpsRetryPoorAccuracyMinutes': settings.gpsRetryPoorAccuracyMinutes,
        'gpsMinDistanceM': settings.gpsMinDistanceM,
      },
      'appState': <String, Object?>{
        'latestSyncMinutes': settings.latestSyncMinutes,
        'historySyncMinutes': settings.historySyncMinutes,
        'uploadEnabled': settings.uploadEnabled,
        'uploadIntervalMinutes': settings.uploadIntervalMinutes,
        'uploadMaxBatchAgeMinutes': settings.uploadMaxBatchAgeMinutes,
        'uploadTargetChunkSize': settings.uploadTargetChunkSize,
        'uploadMaxChunkSize': settings.uploadMaxChunkSize,
      },
      'raw': state.toMap(),
    };
  }

  static List<_HealthPendingItem> _buildHealthItems(
    List<DeviceVitalRecord> vitals,
    List<DeviceMetricRecord> metrics,
    int limit,
  ) {
    final items = <_HealthPendingItem>[
      ...vitals.map(
        (item) => _HealthPendingItem(
          measuredAtIso: item.measuredAtIso,
          sourceAdapterId: item.sourceAdapterId,
          vitalId: item.id,
          metricId: null,
          sample: <String, Object?>{
            't': item.measuredAtIso,
            if (item.pulse > 0) 'hr': item.pulse,
            if (item.spo2 > 0) 'spo2': item.spo2,
            if (item.batteryPct > 0) 'battery': item.batteryPct,
            if (item.sourceLabel.isNotEmpty) 'source': item.sourceLabel,
            if (item.sourcePackageName.isNotEmpty)
              'pkg': item.sourcePackageName,
          },
        ),
      ),
      ...metrics.where(_isUploadableMetric).map(
            (item) => _HealthPendingItem(
              measuredAtIso: item.measuredAtIso,
              sourceAdapterId: item.sourceAdapterId,
              vitalId: null,
              metricId: item.id,
              sample: <String, Object?>{
                't': item.measuredAtIso,
                'steps': item.valueInt ?? item.valueDouble?.round(),
                if (item.sourceLabel.isNotEmpty) 'source': item.sourceLabel,
                if (item.sourcePackageName.isNotEmpty)
                  'pkg': item.sourcePackageName,
              },
            ),
          ),
    ];
    items.sort(
        (left, right) => left.measuredAtIso.compareTo(right.measuredAtIso));
    return items.take(limit).toList(growable: false);
  }

  static bool _isUploadableMetric(DeviceMetricRecord record) {
    if (record.metricKey != 'steps') {
      return false;
    }
    return record.valueInt != null || record.valueDouble != null;
  }

  static String _healthSourceAdapterId(List<_HealthPendingItem> records) {
    if (records.isEmpty) {
      return 'health_connect';
    }
    final first = records.first.sourceAdapterId.trim();
    if (first.isEmpty) {
      return 'health_connect';
    }
    final allSame = records.every((item) => item.sourceAdapterId == first);
    return allSame ? first : 'mixed_health';
  }
}

class _HealthPendingItem {
  const _HealthPendingItem({
    required this.measuredAtIso,
    required this.sourceAdapterId,
    required this.vitalId,
    required this.metricId,
    required this.sample,
  });

  final String measuredAtIso;
  final String sourceAdapterId;
  final String? vitalId;
  final String? metricId;
  final Map<String, Object?> sample;
}
