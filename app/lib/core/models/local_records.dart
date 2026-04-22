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
    required this.uploadState,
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
  final String uploadState;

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
        'upload_state': uploadState,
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
      uploadState: map['upload_state'] as String? ?? 'queued',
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

  String get coordinateLabel =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';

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
    );
  }
}

class LocalDatabaseSummary {
  const LocalDatabaseSummary({
    required this.vitalCount,
    required this.locationCount,
    required this.deviceStateCount,
    required this.pendingVitalCount,
    required this.pendingLocationCount,
    required this.pendingDeviceStateCount,
    required this.lastVital,
    required this.lastLocation,
    required this.lastDeviceState,
  });

  final int vitalCount;
  final int locationCount;
  final int deviceStateCount;
  final int pendingVitalCount;
  final int pendingLocationCount;
  final int pendingDeviceStateCount;
  final DeviceVitalRecord? lastVital;
  final DeviceLocationRecord? lastLocation;
  final DeviceStateRecord? lastDeviceState;

  factory LocalDatabaseSummary.empty() {
    return const LocalDatabaseSummary(
      vitalCount: 0,
      locationCount: 0,
      deviceStateCount: 0,
      pendingVitalCount: 0,
      pendingLocationCount: 0,
      pendingDeviceStateCount: 0,
      lastVital: null,
      lastLocation: null,
      lastDeviceState: null,
    );
  }
}
