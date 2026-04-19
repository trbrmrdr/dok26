String formatRuntimeTimestampLabel(String? isoString, {DateTime? now}) {
  if (isoString == null || isoString.isEmpty) {
    return 'ещё не было';
  }

  final parsed = DateTime.tryParse(isoString);
  if (parsed == null) {
    return 'неизвестно';
  }

  final local = parsed.toLocal();
  final diff = (now ?? DateTime.now()).difference(local);
  if (diff.inSeconds < 45) {
    return 'только что';
  }
  if (diff.inMinutes < 60) {
    return '${diff.inMinutes} мин назад';
  }
  if (diff.inHours < 24) {
    return '${diff.inHours} ч назад';
  }

  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(local.day)}.${two(local.month)} ${two(local.hour)}:${two(local.minute)}';
}

class QueuedVitalSample {
  const QueuedVitalSample({
    required this.id,
    required this.wardId,
    required this.recordedAtIso,
    required this.sourceAdapterId,
    required this.pulse,
    required this.spo2,
    required this.batteryPct,
  });

  final String id;
  final String wardId;
  final String recordedAtIso;
  final String sourceAdapterId;
  final int pulse;
  final int spo2;
  final int batteryPct;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'wardId': wardId,
        'recordedAtIso': recordedAtIso,
        'sourceAdapterId': sourceAdapterId,
        'pulse': pulse,
        'spo2': spo2,
        'batteryPct': batteryPct,
      };

  factory QueuedVitalSample.fromJson(Map<String, dynamic> json) =>
      QueuedVitalSample(
        id: json['id'] as String? ?? '',
        wardId: json['wardId'] as String? ?? '',
        recordedAtIso: json['recordedAtIso'] as String? ?? '',
        sourceAdapterId: json['sourceAdapterId'] as String? ?? '',
        pulse: json['pulse'] as int? ?? 0,
        spo2: json['spo2'] as int? ?? 0,
        batteryPct: json['batteryPct'] as int? ?? 0,
      );
}

class QueuedLocationSample {
  const QueuedLocationSample({
    required this.id,
    required this.wardId,
    required this.recordedAtIso,
    required this.locationLabel,
    required this.sourceAdapterId,
    this.accuracyM,
  });

  final String id;
  final String wardId;
  final String recordedAtIso;
  final String locationLabel;
  final String sourceAdapterId;
  final int? accuracyM;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'wardId': wardId,
        'recordedAtIso': recordedAtIso,
        'locationLabel': locationLabel,
        'sourceAdapterId': sourceAdapterId,
        'accuracyM': accuracyM,
      };

  factory QueuedLocationSample.fromJson(Map<String, dynamic> json) =>
      QueuedLocationSample(
        id: json['id'] as String? ?? '',
        wardId: json['wardId'] as String? ?? '',
        recordedAtIso: json['recordedAtIso'] as String? ?? '',
        locationLabel: json['locationLabel'] as String? ?? '',
        sourceAdapterId: json['sourceAdapterId'] as String? ?? '',
        accuracyM: json['accuracyM'] as int?,
      );
}

class RuntimeEventRecord {
  const RuntimeEventRecord({
    required this.id,
    required this.code,
    required this.message,
    required this.occurredAtIso,
  });

  final String id;
  final String code;
  final String message;
  final String occurredAtIso;

  String get occurredAtLabel =>
      formatRuntimeTimestampLabel(occurredAtIso, now: DateTime.now());

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'code': code,
        'message': message,
        'occurredAtIso': occurredAtIso,
      };

  factory RuntimeEventRecord.fromJson(Map<String, dynamic> json) =>
      RuntimeEventRecord(
        id: json['id'] as String? ?? '',
        code: json['code'] as String? ?? '',
        message: json['message'] as String? ?? '',
        occurredAtIso: json['occurredAtIso'] as String? ?? '',
      );
}

class RuntimeStoreState {
  const RuntimeStoreState({
    required this.activeDeviceLabel,
    required this.activeAdapterLabel,
    required this.pendingVitals,
    required this.pendingLocations,
    required this.recentEvents,
    required this.totalVitalsQueued,
    required this.totalLocationsQueued,
    required this.totalUploadsAcked,
    required this.lastQueuedAtIso,
    required this.lastAckAtIso,
  });

  final String? activeDeviceLabel;
  final String? activeAdapterLabel;
  final List<QueuedVitalSample> pendingVitals;
  final List<QueuedLocationSample> pendingLocations;
  final List<RuntimeEventRecord> recentEvents;
  final int totalVitalsQueued;
  final int totalLocationsQueued;
  final int totalUploadsAcked;
  final String? lastQueuedAtIso;
  final String? lastAckAtIso;

  int get pendingVitalCount => pendingVitals.length;
  int get pendingLocationCount => pendingLocations.length;
  String get lastQueuedLabel => formatRuntimeTimestampLabel(lastQueuedAtIso);
  String get lastAckLabel => formatRuntimeTimestampLabel(lastAckAtIso);
  String get lastEventLabel => recentEvents.isEmpty
      ? 'ещё нет'
      : formatRuntimeTimestampLabel(recentEvents.first.occurredAtIso);
  String get lastEventMessage =>
      recentEvents.isEmpty ? 'Событий ещё не было.' : recentEvents.first.message;
  String get activeDeviceSummary =>
      activeDeviceLabel == null || activeDeviceLabel!.isEmpty
          ? 'устройство ещё не привязано'
          : activeAdapterLabel == null || activeAdapterLabel!.isEmpty
              ? activeDeviceLabel!
              : '$activeDeviceLabel · $activeAdapterLabel';

  RuntimeStoreState copyWith({
    String? activeDeviceLabel,
    String? activeAdapterLabel,
    List<QueuedVitalSample>? pendingVitals,
    List<QueuedLocationSample>? pendingLocations,
    List<RuntimeEventRecord>? recentEvents,
    int? totalVitalsQueued,
    int? totalLocationsQueued,
    int? totalUploadsAcked,
    String? lastQueuedAtIso,
    String? lastAckAtIso,
    bool clearDeviceInfo = false,
  }) {
    return RuntimeStoreState(
      activeDeviceLabel:
          clearDeviceInfo ? null : activeDeviceLabel ?? this.activeDeviceLabel,
      activeAdapterLabel:
          clearDeviceInfo ? null : activeAdapterLabel ?? this.activeAdapterLabel,
      pendingVitals: pendingVitals ?? this.pendingVitals,
      pendingLocations: pendingLocations ?? this.pendingLocations,
      recentEvents: recentEvents ?? this.recentEvents,
      totalVitalsQueued: totalVitalsQueued ?? this.totalVitalsQueued,
      totalLocationsQueued: totalLocationsQueued ?? this.totalLocationsQueued,
      totalUploadsAcked: totalUploadsAcked ?? this.totalUploadsAcked,
      lastQueuedAtIso: lastQueuedAtIso ?? this.lastQueuedAtIso,
      lastAckAtIso: lastAckAtIso ?? this.lastAckAtIso,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'activeDeviceLabel': activeDeviceLabel,
        'activeAdapterLabel': activeAdapterLabel,
        'pendingVitals': pendingVitals.map((item) => item.toJson()).toList(),
        'pendingLocations':
            pendingLocations.map((item) => item.toJson()).toList(),
        'recentEvents': recentEvents.map((item) => item.toJson()).toList(),
        'totalVitalsQueued': totalVitalsQueued,
        'totalLocationsQueued': totalLocationsQueued,
        'totalUploadsAcked': totalUploadsAcked,
        'lastQueuedAtIso': lastQueuedAtIso,
        'lastAckAtIso': lastAckAtIso,
      };

  factory RuntimeStoreState.fromJson(Map<String, dynamic> json) =>
      RuntimeStoreState(
        activeDeviceLabel: json['activeDeviceLabel'] as String?,
        activeAdapterLabel: json['activeAdapterLabel'] as String?,
        pendingVitals: ((json['pendingVitals'] as List<dynamic>? ?? <dynamic>[])
                .map(
                  (item) => QueuedVitalSample.fromJson(
                    (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
                  ),
                ))
            .toList(),
        pendingLocations:
            ((json['pendingLocations'] as List<dynamic>? ?? <dynamic>[])
                    .map(
                      (item) => QueuedLocationSample.fromJson(
                        (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
                      ),
                    ))
                .toList(),
        recentEvents: ((json['recentEvents'] as List<dynamic>? ?? <dynamic>[])
                .map(
                  (item) => RuntimeEventRecord.fromJson(
                    (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
                  ),
                ))
            .toList(),
        totalVitalsQueued: json['totalVitalsQueued'] as int? ?? 0,
        totalLocationsQueued: json['totalLocationsQueued'] as int? ?? 0,
        totalUploadsAcked: json['totalUploadsAcked'] as int? ?? 0,
        lastQueuedAtIso: json['lastQueuedAtIso'] as String?,
        lastAckAtIso: json['lastAckAtIso'] as String?,
      );

  factory RuntimeStoreState.empty() => const RuntimeStoreState(
        activeDeviceLabel: null,
        activeAdapterLabel: null,
        pendingVitals: <QueuedVitalSample>[],
        pendingLocations: <QueuedLocationSample>[],
        recentEvents: <RuntimeEventRecord>[],
        totalVitalsQueued: 0,
        totalLocationsQueued: 0,
        totalUploadsAcked: 0,
        lastQueuedAtIso: null,
        lastAckAtIso: null,
      );
}
