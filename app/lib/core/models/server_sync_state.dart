class ServerSyncState {
  const ServerSyncState({
    required this.serverDeviceId,
    required this.serverStableDeviceKey,
    required this.registeredAtIso,
    required this.lastBootstrapStatus,
    required this.lastBootstrapAtIso,
    required this.lastUploadStatus,
    required this.lastUploadError,
    required this.lastUploadAtIso,
    required this.lastSuccessfulUploadAtIso,
    required this.serverAvailable,
    required this.lastReachabilityStatus,
    required this.lastReachabilityAtIso,
    required this.lastAcceptedLocationChunkKey,
    required this.lastAcceptedHealthChunkKey,
    required this.lastAcceptedDeviceStateKey,
    required this.lastAcceptedRuntimeLogChunkKey,
    required this.lastPolicyRevision,
    required this.lastPolicyStatus,
    required this.lastPolicyFetchAtIso,
    required this.lastPolicyAppliedAtIso,
    required this.lastServerNoticeId,
  });

  final String serverDeviceId;
  final String serverStableDeviceKey;
  final String registeredAtIso;
  final String lastBootstrapStatus;
  final String lastBootstrapAtIso;
  final String lastUploadStatus;
  final String lastUploadError;
  final String lastUploadAtIso;
  final String lastSuccessfulUploadAtIso;
  final bool serverAvailable;
  final String lastReachabilityStatus;
  final String lastReachabilityAtIso;
  final String lastAcceptedLocationChunkKey;
  final String lastAcceptedHealthChunkKey;
  final String lastAcceptedDeviceStateKey;
  final String lastAcceptedRuntimeLogChunkKey;
  final String lastPolicyRevision;
  final String lastPolicyStatus;
  final String lastPolicyFetchAtIso;
  final String lastPolicyAppliedAtIso;
  final String lastServerNoticeId;

  bool get isRegistered => serverDeviceId.isNotEmpty;

  ServerSyncState copyWith({
    String? serverDeviceId,
    String? serverStableDeviceKey,
    String? registeredAtIso,
    String? lastBootstrapStatus,
    String? lastBootstrapAtIso,
    String? lastUploadStatus,
    String? lastUploadError,
    String? lastUploadAtIso,
    String? lastSuccessfulUploadAtIso,
    bool? serverAvailable,
    String? lastReachabilityStatus,
    String? lastReachabilityAtIso,
    String? lastAcceptedLocationChunkKey,
    String? lastAcceptedHealthChunkKey,
    String? lastAcceptedDeviceStateKey,
    String? lastAcceptedRuntimeLogChunkKey,
    String? lastPolicyRevision,
    String? lastPolicyStatus,
    String? lastPolicyFetchAtIso,
    String? lastPolicyAppliedAtIso,
    String? lastServerNoticeId,
  }) {
    return ServerSyncState(
      serverDeviceId: serverDeviceId ?? this.serverDeviceId,
      serverStableDeviceKey:
          serverStableDeviceKey ?? this.serverStableDeviceKey,
      registeredAtIso: registeredAtIso ?? this.registeredAtIso,
      lastBootstrapStatus: lastBootstrapStatus ?? this.lastBootstrapStatus,
      lastBootstrapAtIso: lastBootstrapAtIso ?? this.lastBootstrapAtIso,
      lastUploadStatus: lastUploadStatus ?? this.lastUploadStatus,
      lastUploadError: lastUploadError ?? this.lastUploadError,
      lastUploadAtIso: lastUploadAtIso ?? this.lastUploadAtIso,
      lastSuccessfulUploadAtIso:
          lastSuccessfulUploadAtIso ?? this.lastSuccessfulUploadAtIso,
      serverAvailable: serverAvailable ?? this.serverAvailable,
      lastReachabilityStatus:
          lastReachabilityStatus ?? this.lastReachabilityStatus,
      lastReachabilityAtIso:
          lastReachabilityAtIso ?? this.lastReachabilityAtIso,
      lastAcceptedLocationChunkKey:
          lastAcceptedLocationChunkKey ?? this.lastAcceptedLocationChunkKey,
      lastAcceptedHealthChunkKey:
          lastAcceptedHealthChunkKey ?? this.lastAcceptedHealthChunkKey,
      lastAcceptedDeviceStateKey:
          lastAcceptedDeviceStateKey ?? this.lastAcceptedDeviceStateKey,
      lastAcceptedRuntimeLogChunkKey:
          lastAcceptedRuntimeLogChunkKey ?? this.lastAcceptedRuntimeLogChunkKey,
      lastPolicyRevision: lastPolicyRevision ?? this.lastPolicyRevision,
      lastPolicyStatus: lastPolicyStatus ?? this.lastPolicyStatus,
      lastPolicyFetchAtIso: lastPolicyFetchAtIso ?? this.lastPolicyFetchAtIso,
      lastPolicyAppliedAtIso:
          lastPolicyAppliedAtIso ?? this.lastPolicyAppliedAtIso,
      lastServerNoticeId: lastServerNoticeId ?? this.lastServerNoticeId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'serverDeviceId': serverDeviceId,
        'serverStableDeviceKey': serverStableDeviceKey,
        'registeredAtIso': registeredAtIso,
        'lastBootstrapStatus': lastBootstrapStatus,
        'lastBootstrapAtIso': lastBootstrapAtIso,
        'lastUploadStatus': lastUploadStatus,
        'lastUploadError': lastUploadError,
        'lastUploadAtIso': lastUploadAtIso,
        'lastSuccessfulUploadAtIso': lastSuccessfulUploadAtIso,
        'serverAvailable': serverAvailable,
        'lastReachabilityStatus': lastReachabilityStatus,
        'lastReachabilityAtIso': lastReachabilityAtIso,
        'lastAcceptedLocationChunkKey': lastAcceptedLocationChunkKey,
        'lastAcceptedHealthChunkKey': lastAcceptedHealthChunkKey,
        'lastAcceptedDeviceStateKey': lastAcceptedDeviceStateKey,
        'lastAcceptedRuntimeLogChunkKey': lastAcceptedRuntimeLogChunkKey,
        'lastPolicyRevision': lastPolicyRevision,
        'lastPolicyStatus': lastPolicyStatus,
        'lastPolicyFetchAtIso': lastPolicyFetchAtIso,
        'lastPolicyAppliedAtIso': lastPolicyAppliedAtIso,
        'lastServerNoticeId': lastServerNoticeId,
      };

  factory ServerSyncState.fromJson(Map<String, dynamic> json) {
    final lastUploadStatus = json['lastUploadStatus'] as String? ?? '';
    final lastUploadAtIso = json['lastUploadAtIso'] as String? ?? '';
    final lastSuccessfulUploadAtIso = json['lastSuccessfulUploadAtIso']
            as String? ??
        (lastUploadStatus == 'ok' || lastUploadStatus.startsWith('accepted_')
            ? lastUploadAtIso
            : '');

    return ServerSyncState(
      serverDeviceId: json['serverDeviceId'] as String? ?? '',
      serverStableDeviceKey: json['serverStableDeviceKey'] as String? ?? '',
      registeredAtIso: json['registeredAtIso'] as String? ?? '',
      lastBootstrapStatus: json['lastBootstrapStatus'] as String? ?? '',
      lastBootstrapAtIso: json['lastBootstrapAtIso'] as String? ?? '',
      lastUploadStatus: lastUploadStatus,
      lastUploadError: json['lastUploadError'] as String? ?? '',
      lastUploadAtIso: lastUploadAtIso,
      lastSuccessfulUploadAtIso: lastSuccessfulUploadAtIso,
      serverAvailable: json['serverAvailable'] as bool? ?? true,
      lastReachabilityStatus: json['lastReachabilityStatus'] as String? ?? '',
      lastReachabilityAtIso: json['lastReachabilityAtIso'] as String? ?? '',
      lastAcceptedLocationChunkKey:
          json['lastAcceptedLocationChunkKey'] as String? ?? '',
      lastAcceptedHealthChunkKey:
          json['lastAcceptedHealthChunkKey'] as String? ?? '',
      lastAcceptedDeviceStateKey:
          json['lastAcceptedDeviceStateKey'] as String? ?? '',
      lastAcceptedRuntimeLogChunkKey:
          json['lastAcceptedRuntimeLogChunkKey'] as String? ?? '',
      lastPolicyRevision: json['lastPolicyRevision'] as String? ?? '',
      lastPolicyStatus: json['lastPolicyStatus'] as String? ?? '',
      lastPolicyFetchAtIso: json['lastPolicyFetchAtIso'] as String? ?? '',
      lastPolicyAppliedAtIso: json['lastPolicyAppliedAtIso'] as String? ?? '',
      lastServerNoticeId: json['lastServerNoticeId'] as String? ?? '',
    );
  }

  factory ServerSyncState.empty() => const ServerSyncState(
        serverDeviceId: '',
        serverStableDeviceKey: '',
        registeredAtIso: '',
        lastBootstrapStatus: '',
        lastBootstrapAtIso: '',
        lastUploadStatus: '',
        lastUploadError: '',
        lastUploadAtIso: '',
        lastSuccessfulUploadAtIso: '',
        serverAvailable: true,
        lastReachabilityStatus: '',
        lastReachabilityAtIso: '',
        lastAcceptedLocationChunkKey: '',
        lastAcceptedHealthChunkKey: '',
        lastAcceptedDeviceStateKey: '',
        lastAcceptedRuntimeLogChunkKey: '',
        lastPolicyRevision: '',
        lastPolicyStatus: '',
        lastPolicyFetchAtIso: '',
        lastPolicyAppliedAtIso: '',
        lastServerNoticeId: '',
      );
}
