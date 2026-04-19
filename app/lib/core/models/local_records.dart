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

class LocalDatabaseSummary {
  const LocalDatabaseSummary({
    required this.vitalCount,
    required this.locationCount,
    required this.pendingVitalCount,
    required this.pendingLocationCount,
    required this.lastVital,
    required this.lastLocation,
  });

  final int vitalCount;
  final int locationCount;
  final int pendingVitalCount;
  final int pendingLocationCount;
  final DeviceVitalRecord? lastVital;
  final DeviceLocationRecord? lastLocation;

  factory LocalDatabaseSummary.empty() {
    return const LocalDatabaseSummary(
      vitalCount: 0,
      locationCount: 0,
      pendingVitalCount: 0,
      pendingLocationCount: 0,
      lastVital: null,
      lastLocation: null,
    );
  }
}
