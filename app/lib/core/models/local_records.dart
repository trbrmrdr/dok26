import 'dart:convert';

class DeviceVitalRecord {
  const DeviceVitalRecord({
    required this.id,
    required this.wardId,
    required this.deviceId,
    required this.sourceAdapterId,
    required this.measuredAtIso,
    required this.receivedAtIso,
    required this.pulse,
    required this.spo2,
    required this.batteryPct,
    required this.sourcePackageName,
    required this.sourceLabel,
    required this.uploadState,
    this.sourceAppVersion = '',
    this.sourceAppPackageName = '',
  });

  final String id;
  final String wardId;
  final String deviceId;
  final String sourceAdapterId;
  final String measuredAtIso;
  final String receivedAtIso;
  final int pulse;
  final int spo2;
  final int batteryPct;
  final String sourcePackageName;
  final String sourceLabel;
  final String uploadState;
  final String sourceAppVersion;
  final String sourceAppPackageName;

  DeviceVitalRecord copyWith({
    String? uploadState,
    String? sourceAppVersion,
    String? sourceAppPackageName,
  }) {
    return DeviceVitalRecord(
      id: id,
      wardId: wardId,
      deviceId: deviceId,
      sourceAdapterId: sourceAdapterId,
      measuredAtIso: measuredAtIso,
      receivedAtIso: receivedAtIso,
      pulse: pulse,
      spo2: spo2,
      batteryPct: batteryPct,
      sourcePackageName: sourcePackageName,
      sourceLabel: sourceLabel,
      uploadState: uploadState ?? this.uploadState,
      sourceAppVersion: sourceAppVersion ?? this.sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName ?? this.sourceAppPackageName,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'ward_id': wardId,
        'device_id': deviceId,
        'source_adapter_id': sourceAdapterId,
        'measured_at_iso': measuredAtIso,
        'received_at_iso': receivedAtIso,
        'pulse': pulse,
        'spo2': spo2,
        'battery_pct': batteryPct,
        'source_package_name': sourcePackageName,
        'source_label': sourceLabel,
        'upload_state': uploadState,
        'source_app_version': sourceAppVersion,
        'source_app_package_name': sourceAppPackageName,
      };

  factory DeviceVitalRecord.fromMap(Map<String, Object?> map) {
    return DeviceVitalRecord(
      id: map['id'] as String? ?? '',
      wardId: map['ward_id'] as String? ?? '',
      deviceId: map['device_id'] as String? ?? '',
      sourceAdapterId: map['source_adapter_id'] as String? ?? '',
      measuredAtIso: map['measured_at_iso'] as String? ?? '',
      receivedAtIso: map['received_at_iso'] as String? ?? '',
      pulse: (map['pulse'] as num?)?.toInt() ?? 0,
      spo2: (map['spo2'] as num?)?.toInt() ?? 0,
      batteryPct: (map['battery_pct'] as num?)?.toInt() ?? 0,
      sourcePackageName: map['source_package_name'] as String? ?? '',
      sourceLabel: map['source_label'] as String? ?? '',
      uploadState: map['upload_state'] as String? ?? 'queued',
      sourceAppVersion: map['source_app_version'] as String? ??
          map['sourceAppVersion'] as String? ??
          '',
      sourceAppPackageName: map['source_app_package_name'] as String? ??
          map['sourceAppPackageName'] as String? ??
          '',
    );
  }
}

class DeviceMetricRecord {
  const DeviceMetricRecord({
    required this.id,
    required this.wardId,
    required this.deviceId,
    required this.sourceAdapterId,
    required this.metricKey,
    required this.unit,
    required this.measuredAtIso,
    required this.receivedAtIso,
    required this.valueInt,
    required this.valueDouble,
    required this.windowStartIso,
    required this.windowEndIso,
    required this.sourcePackageName,
    required this.sourceLabel,
    required this.uploadState,
    this.sourceAppVersion = '',
    this.sourceAppPackageName = '',
  });

  final String id;
  final String wardId;
  final String deviceId;
  final String sourceAdapterId;
  final String metricKey;
  final String unit;
  final String measuredAtIso;
  final String receivedAtIso;
  final int? valueInt;
  final double? valueDouble;
  final String? windowStartIso;
  final String? windowEndIso;
  final String sourcePackageName;
  final String sourceLabel;
  final String uploadState;
  final String sourceAppVersion;
  final String sourceAppPackageName;

  DeviceMetricRecord copyWith({
    String? uploadState,
    String? sourceAppVersion,
    String? sourceAppPackageName,
  }) {
    return DeviceMetricRecord(
      id: id,
      wardId: wardId,
      deviceId: deviceId,
      sourceAdapterId: sourceAdapterId,
      metricKey: metricKey,
      unit: unit,
      measuredAtIso: measuredAtIso,
      receivedAtIso: receivedAtIso,
      valueInt: valueInt,
      valueDouble: valueDouble,
      windowStartIso: windowStartIso,
      windowEndIso: windowEndIso,
      sourcePackageName: sourcePackageName,
      sourceLabel: sourceLabel,
      uploadState: uploadState ?? this.uploadState,
      sourceAppVersion: sourceAppVersion ?? this.sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName ?? this.sourceAppPackageName,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'ward_id': wardId,
        'device_id': deviceId,
        'source_adapter_id': sourceAdapterId,
        'metric_key': metricKey,
        'unit': unit,
        'measured_at_iso': measuredAtIso,
        'received_at_iso': receivedAtIso,
        'value_int': valueInt,
        'value_double': valueDouble,
        'window_start_iso': windowStartIso,
        'window_end_iso': windowEndIso,
        'source_package_name': sourcePackageName,
        'source_label': sourceLabel,
        'upload_state': uploadState,
        'source_app_version': sourceAppVersion,
        'source_app_package_name': sourceAppPackageName,
      };

  factory DeviceMetricRecord.fromMap(Map<String, Object?> map) {
    return DeviceMetricRecord(
      id: map['id'] as String? ?? '',
      wardId: map['ward_id'] as String? ?? '',
      deviceId: map['device_id'] as String? ?? '',
      sourceAdapterId: map['source_adapter_id'] as String? ?? '',
      metricKey: map['metric_key'] as String? ?? '',
      unit: map['unit'] as String? ?? '',
      measuredAtIso: map['measured_at_iso'] as String? ?? '',
      receivedAtIso: map['received_at_iso'] as String? ?? '',
      valueInt: (map['value_int'] as num?)?.toInt(),
      valueDouble: (map['value_double'] as num?)?.toDouble(),
      windowStartIso: map['window_start_iso'] as String?,
      windowEndIso: map['window_end_iso'] as String?,
      sourcePackageName: map['source_package_name'] as String? ?? '',
      sourceLabel: map['source_label'] as String? ?? '',
      uploadState: map['upload_state'] as String? ?? 'queued',
      sourceAppVersion: map['source_app_version'] as String? ??
          map['sourceAppVersion'] as String? ??
          '',
      sourceAppPackageName: map['source_app_package_name'] as String? ??
          map['sourceAppPackageName'] as String? ??
          '',
    );
  }
}

class DeviceLocationRecord {
  const DeviceLocationRecord({
    required this.id,
    required this.wardId,
    required this.deviceId,
    required this.sourceAdapterId,
    required this.measuredAtIso,
    required this.receivedAtIso,
    required this.latitude,
    required this.longitude,
    required this.accuracyM,
    required this.provider,
    required this.uploadState,
    this.sourceAppVersion = '',
    this.sourceAppPackageName = '',
  });

  final String id;
  final String wardId;
  final String deviceId;
  final String sourceAdapterId;
  final String measuredAtIso;
  final String receivedAtIso;
  final double latitude;
  final double longitude;
  final double accuracyM;
  final String provider;
  final String uploadState;
  final String sourceAppVersion;
  final String sourceAppPackageName;

  String get coordinateLabel =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

  DeviceLocationRecord copyWith({
    String? uploadState,
    String? sourceAppVersion,
    String? sourceAppPackageName,
  }) {
    return DeviceLocationRecord(
      id: id,
      wardId: wardId,
      deviceId: deviceId,
      sourceAdapterId: sourceAdapterId,
      measuredAtIso: measuredAtIso,
      receivedAtIso: receivedAtIso,
      latitude: latitude,
      longitude: longitude,
      accuracyM: accuracyM,
      provider: provider,
      uploadState: uploadState ?? this.uploadState,
      sourceAppVersion: sourceAppVersion ?? this.sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName ?? this.sourceAppPackageName,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'ward_id': wardId,
        'device_id': deviceId,
        'source_adapter_id': sourceAdapterId,
        'measured_at_iso': measuredAtIso,
        'received_at_iso': receivedAtIso,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy_m': accuracyM,
        'provider': provider,
        'upload_state': uploadState,
        'source_app_version': sourceAppVersion,
        'source_app_package_name': sourceAppPackageName,
      };

  factory DeviceLocationRecord.fromMap(Map<String, Object?> map) {
    return DeviceLocationRecord(
      id: map['id'] as String? ?? '',
      wardId: map['ward_id'] as String? ?? '',
      deviceId: map['device_id'] as String? ?? '',
      sourceAdapterId: map['source_adapter_id'] as String? ?? '',
      measuredAtIso: map['measured_at_iso'] as String? ?? '',
      receivedAtIso: map['received_at_iso'] as String? ?? '',
      latitude: (map['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (map['longitude'] as num?)?.toDouble() ?? 0,
      accuracyM: (map['accuracy_m'] as num?)?.toDouble() ?? 0,
      provider: map['provider'] as String? ?? 'unknown',
      uploadState: map['upload_state'] as String? ?? 'queued',
      sourceAppVersion: map['source_app_version'] as String? ??
          map['sourceAppVersion'] as String? ??
          '',
      sourceAppPackageName: map['source_app_package_name'] as String? ??
          map['sourceAppPackageName'] as String? ??
          '',
    );
  }
}

class DeviceStateRecord {
  const DeviceStateRecord({
    required this.id,
    required this.wardId,
    required this.deviceId,
    required this.sourceAdapterId,
    required this.recordedAtIso,
    required this.receivedAtIso,
    required this.isConnected,
    required this.batteryPct,
    required this.syncState,
    required this.statusText,
    required this.gattServiceCount,
    required this.gattCharacteristicCount,
    required this.uploadState,
    this.sourceAppVersion = '',
    this.sourceAppPackageName = '',
  });

  final String id;
  final String wardId;
  final String deviceId;
  final String sourceAdapterId;
  final String recordedAtIso;
  final String receivedAtIso;
  final bool isConnected;
  final int? batteryPct;
  final String syncState;
  final String statusText;
  final int gattServiceCount;
  final int gattCharacteristicCount;
  final String uploadState;
  final String sourceAppVersion;
  final String sourceAppPackageName;

  DeviceStateRecord copyWith({
    String? uploadState,
    String? sourceAppVersion,
    String? sourceAppPackageName,
  }) {
    return DeviceStateRecord(
      id: id,
      wardId: wardId,
      deviceId: deviceId,
      sourceAdapterId: sourceAdapterId,
      recordedAtIso: recordedAtIso,
      receivedAtIso: receivedAtIso,
      isConnected: isConnected,
      batteryPct: batteryPct,
      syncState: syncState,
      statusText: statusText,
      gattServiceCount: gattServiceCount,
      gattCharacteristicCount: gattCharacteristicCount,
      uploadState: uploadState ?? this.uploadState,
      sourceAppVersion: sourceAppVersion ?? this.sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName ?? this.sourceAppPackageName,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'ward_id': wardId,
        'device_id': deviceId,
        'source_adapter_id': sourceAdapterId,
        'recorded_at_iso': recordedAtIso,
        'received_at_iso': receivedAtIso,
        'is_connected': isConnected ? 1 : 0,
        'battery_pct': batteryPct,
        'sync_state': syncState,
        'status_text': statusText,
        'gatt_service_count': gattServiceCount,
        'gatt_characteristic_count': gattCharacteristicCount,
        'upload_state': uploadState,
        'source_app_version': sourceAppVersion,
        'source_app_package_name': sourceAppPackageName,
      };

  factory DeviceStateRecord.fromMap(Map<String, Object?> map) {
    return DeviceStateRecord(
      id: map['id'] as String? ?? '',
      wardId: map['ward_id'] as String? ?? '',
      deviceId: map['device_id'] as String? ?? '',
      sourceAdapterId: map['source_adapter_id'] as String? ?? '',
      recordedAtIso: map['recorded_at_iso'] as String? ?? '',
      receivedAtIso: map['received_at_iso'] as String? ?? '',
      isConnected: ((map['is_connected'] as num?)?.toInt() ?? 0) == 1,
      batteryPct: (map['battery_pct'] as num?)?.toInt(),
      syncState: map['sync_state'] as String? ?? '',
      statusText: map['status_text'] as String? ?? '',
      gattServiceCount: (map['gatt_service_count'] as num?)?.toInt() ?? 0,
      gattCharacteristicCount:
          (map['gatt_characteristic_count'] as num?)?.toInt() ?? 0,
      uploadState: map['upload_state'] as String? ?? 'queued',
      sourceAppVersion: map['source_app_version'] as String? ??
          map['sourceAppVersion'] as String? ??
          '',
      sourceAppPackageName: map['source_app_package_name'] as String? ??
          map['sourceAppPackageName'] as String? ??
          '',
    );
  }
}

class RuntimeLogRecord {
  const RuntimeLogRecord({
    required this.id,
    required this.recordedAtIso,
    required this.createdAtIso,
    required this.scope,
    required this.level,
    required this.message,
    required this.tags,
    required this.context,
    required this.uploadState,
    required this.uploadedAtIso,
    required this.uploadAttemptCount,
    this.sourceAppVersion = '',
    this.sourceAppPackageName = '',
  });

  final String id;
  final String recordedAtIso;
  final String createdAtIso;
  final String scope;
  final String level;
  final String message;
  final List<String> tags;
  final Map<String, Object?> context;
  final String uploadState;
  final String? uploadedAtIso;
  final int uploadAttemptCount;
  final String sourceAppVersion;
  final String sourceAppPackageName;

  String? get error {
    final raw = context['error'];
    return raw?.toString();
  }

  String? get stackTrace {
    final raw = context['stackTrace'];
    return raw?.toString();
  }

  RuntimeLogRecord copyWith({
    String? uploadState,
    String? uploadedAtIso,
    int? uploadAttemptCount,
    String? sourceAppVersion,
    String? sourceAppPackageName,
  }) {
    return RuntimeLogRecord(
      id: id,
      recordedAtIso: recordedAtIso,
      createdAtIso: createdAtIso,
      scope: scope,
      level: level,
      message: message,
      tags: tags,
      context: context,
      uploadState: uploadState ?? this.uploadState,
      uploadedAtIso: uploadedAtIso ?? this.uploadedAtIso,
      uploadAttemptCount: uploadAttemptCount ?? this.uploadAttemptCount,
      sourceAppVersion: sourceAppVersion ?? this.sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName ?? this.sourceAppPackageName,
    );
  }

  Map<String, Object?> toMap() => <String, Object?>{
        'id': id,
        'recorded_at_iso': recordedAtIso,
        'created_at_iso': createdAtIso,
        'scope': scope,
        'level': level,
        'message': message,
        'tags_json': jsonEncode(tags),
        'context_json': jsonEncode(context),
        'upload_state': uploadState,
        'uploaded_at_iso': uploadedAtIso,
        'upload_attempt_count': uploadAttemptCount,
        'source_app_version': sourceAppVersion,
        'source_app_package_name': sourceAppPackageName,
      };

  factory RuntimeLogRecord.fromMap(Map<String, Object?> map) {
    final recordedAtIso = map['recorded_at_iso'] as String? ??
        map['recordedAtIso'] as String? ??
        '';
    final createdAtIso = map['created_at_iso'] as String? ??
        map['createdAtIso'] as String? ??
        recordedAtIso;
    return RuntimeLogRecord(
      id: map['id'] as String? ?? '',
      recordedAtIso: recordedAtIso,
      createdAtIso: createdAtIso,
      scope: map['scope'] as String? ?? 'runtime',
      level: map['level'] as String? ?? 'info',
      message: map['message'] as String? ?? '',
      tags: _decodeStringList(
        map['tags_json'] ?? map['tags'] ?? const <String>[],
      ),
      context: _decodeObjectMap(
        map['context_json'] ?? map['context'] ?? const <String, Object?>{},
      ),
      uploadState: map['upload_state'] as String? ??
          map['uploadState'] as String? ??
          'queued',
      uploadedAtIso:
          map['uploaded_at_iso'] as String? ?? map['uploadedAtIso'] as String?,
      uploadAttemptCount: (map['upload_attempt_count'] as num?)?.toInt() ??
          (map['uploadAttemptCount'] as num?)?.toInt() ??
          0,
      sourceAppVersion: map['source_app_version'] as String? ??
          map['sourceAppVersion'] as String? ??
          '',
      sourceAppPackageName: map['source_app_package_name'] as String? ??
          map['sourceAppPackageName'] as String? ??
          '',
    );
  }
}

class LocalDatabaseSummary {
  const LocalDatabaseSummary({
    required this.vitalCount,
    required this.metricCount,
    required this.locationCount,
    required this.deviceStateCount,
    required this.pendingVitalCount,
    required this.pendingMetricCount,
    required this.pendingLocationCount,
    required this.pendingDeviceStateCount,
    required this.lastVital,
    required this.lastMetric,
    required this.lastLocation,
    required this.lastDeviceState,
  });

  final int vitalCount;
  final int metricCount;
  final int locationCount;
  final int deviceStateCount;
  final int pendingVitalCount;
  final int pendingMetricCount;
  final int pendingLocationCount;
  final int pendingDeviceStateCount;
  final DeviceVitalRecord? lastVital;
  final DeviceMetricRecord? lastMetric;
  final DeviceLocationRecord? lastLocation;
  final DeviceStateRecord? lastDeviceState;

  factory LocalDatabaseSummary.empty() {
    return const LocalDatabaseSummary(
      vitalCount: 0,
      metricCount: 0,
      locationCount: 0,
      deviceStateCount: 0,
      pendingVitalCount: 0,
      pendingMetricCount: 0,
      pendingLocationCount: 0,
      pendingDeviceStateCount: 0,
      lastVital: null,
      lastMetric: null,
      lastLocation: null,
      lastDeviceState: null,
    );
  }
}

List<String> _decodeStringList(Object? raw) {
  final value = _decodeJsonValue(raw);
  if (value is! List) {
    return <String>[];
  }
  return value
      .map((item) => item.toString().trim())
      .where((item) => item.isNotEmpty)
      .toList(growable: false);
}

Map<String, Object?> _decodeObjectMap(Object? raw) {
  final value = _decodeJsonValue(raw);
  if (value is! Map) {
    return <String, Object?>{};
  }
  return value.map(
    (key, value) => MapEntry(key.toString(), _normalizeJsonValue(value)),
  );
}

Object? _decodeJsonValue(Object? raw) {
  if (raw is String) {
    if (raw.trim().isEmpty) {
      return null;
    }
    try {
      return jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }
  return raw;
}

Object? _normalizeJsonValue(Object? value) {
  if (value == null || value is String || value is num || value is bool) {
    return value;
  }
  if (value is Map) {
    return value.map(
      (key, nested) => MapEntry(key.toString(), _normalizeJsonValue(nested)),
    );
  }
  if (value is Iterable) {
    return value.map(_normalizeJsonValue).toList(growable: false);
  }
  return value.toString();
}
