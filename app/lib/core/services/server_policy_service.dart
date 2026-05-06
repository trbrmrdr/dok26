import '../models/forms.dart';
import '../models/server_sync_state.dart';

class ServerPolicyNotice {
  const ServerPolicyNotice({
    required this.enabled,
    required this.id,
    required this.title,
    required this.body,
  });

  final bool enabled;
  final String id;
  final String title;
  final String body;

  bool get isValid =>
      enabled && id.isNotEmpty && title.isNotEmpty && body.isNotEmpty;
}

class ServerRuntimePolicy {
  const ServerRuntimePolicy({
    required this.revision,
    required this.updatedAtIso,
    required this.gpsEnabled,
    required this.latestSyncSeconds,
    required this.gpsIntervalSeconds,
    required this.gpsAccuracyTargetM,
    required this.gpsRetryPoorAccuracySeconds,
    required this.gpsMinDistanceM,
    required this.healthConnectEnabled,
    required this.bleEnabled,
    required this.uploadEnabled,
    required this.uploadIntervalSeconds,
    required this.uploadMaxChunkSize,
    required this.appUpdateEnabled,
    required this.appUpdateMetadataUrl,
    required this.appUpdateCheckIntervalSeconds,
    required this.appUpdateAutoDownload,
    required this.appUpdateAutoInstall,
    required this.notice,
  });

  final String revision;
  final String updatedAtIso;
  final bool? gpsEnabled;
  final int? latestSyncSeconds;
  final int? gpsIntervalSeconds;
  final int? gpsAccuracyTargetM;
  final int? gpsRetryPoorAccuracySeconds;
  final int? gpsMinDistanceM;
  final bool? healthConnectEnabled;
  final bool? bleEnabled;
  final bool? uploadEnabled;
  final int? uploadIntervalSeconds;
  final int? uploadMaxChunkSize;
  final bool? appUpdateEnabled;
  final String? appUpdateMetadataUrl;
  final int? appUpdateCheckIntervalSeconds;
  final bool? appUpdateAutoDownload;
  final bool? appUpdateAutoInstall;
  final ServerPolicyNotice? notice;

  bool get hasIdentity => revision.isNotEmpty || updatedAtIso.isNotEmpty;

  AppSettings applyTo(AppSettings settings) {
    return settings.copyWith(
      latestSyncSeconds:
          _bounded(latestSyncSeconds, settings.latestSyncSeconds, 1, 86400),
      gpsEnabled: gpsEnabled ?? settings.gpsEnabled,
      gpsIntervalSeconds:
          _bounded(gpsIntervalSeconds, settings.gpsIntervalSeconds, 1, 86400),
      gpsAccuracyTargetM:
          _bounded(gpsAccuracyTargetM, settings.gpsAccuracyTargetM, 1, 5000),
      gpsRetryPoorAccuracySeconds: _bounded(
        gpsRetryPoorAccuracySeconds,
        settings.gpsRetryPoorAccuracySeconds,
        1,
        86400,
      ),
      gpsMinDistanceM:
          _bounded(gpsMinDistanceM, settings.gpsMinDistanceM, 0, 10000),
      healthConnectEnabled:
          healthConnectEnabled ?? settings.healthConnectEnabled,
      bleEnabled: bleEnabled ?? settings.bleEnabled,
      uploadEnabled: uploadEnabled ?? settings.uploadEnabled,
      uploadIntervalSeconds: _bounded(
        uploadIntervalSeconds,
        settings.uploadIntervalSeconds,
        1,
        86400,
      ),
      uploadMaxChunkSize:
          _bounded(uploadMaxChunkSize, settings.uploadMaxChunkSize, 1, 30),
      appUpdateEnabled: appUpdateEnabled ?? settings.appUpdateEnabled,
      appUpdateMetadataUrl:
          appUpdateMetadataUrl ?? settings.appUpdateMetadataUrl,
      appUpdateCheckIntervalSeconds: _bounded(
        appUpdateCheckIntervalSeconds,
        settings.appUpdateCheckIntervalSeconds,
        30,
        86400,
      ),
      appUpdateAutoDownload:
          appUpdateAutoDownload ?? settings.appUpdateAutoDownload,
      appUpdateAutoInstall:
          appUpdateAutoInstall ?? settings.appUpdateAutoInstall,
    );
  }

  factory ServerRuntimePolicy.fromBootstrapResponse(
    Map<String, dynamic> response,
  ) {
    final policy = _objectValue(
      response['policy'] ??
          response['runtimePolicy'] ??
          response['runtime_policy'] ??
          response['config'],
    );
    return ServerRuntimePolicy.fromJson(policy);
  }

  factory ServerRuntimePolicy.fromJson(Map<String, dynamic> json) {
    final timings = _objectValue(json['timings']);
    final modules = _objectValue(json['modules']);
    final appUpdate = _objectValue(json['appUpdate'] ?? json['app_update']);
    final noticeJson = _objectValue(json['notice']);
    final notice = ServerPolicyNotice(
      enabled: _boolValue(noticeJson['enabled']) ?? false,
      id: _textValue(noticeJson['id']),
      title: _textValue(noticeJson['title']),
      body: _textValue(noticeJson['body']),
    );

    return ServerRuntimePolicy(
      revision: _textValue(json['revision']),
      updatedAtIso: _textValue(json['updatedAt'] ?? json['updated_at']),
      gpsEnabled: _boolValue(modules['gps'] ?? json['gpsEnabled']),
      latestSyncSeconds:
          _intValue(json['latestSyncSeconds'] ?? timings['latestSyncSeconds']),
      gpsIntervalSeconds: _intValue(
          json['gpsIntervalSeconds'] ?? timings['gpsIntervalSeconds']),
      gpsAccuracyTargetM: _intValue(
          json['gpsAccuracyTargetM'] ?? timings['gpsAccuracyTargetM']),
      gpsRetryPoorAccuracySeconds: _intValue(
        json['gpsRetryPoorAccuracySeconds'] ??
            timings['gpsRetryPoorAccuracySeconds'],
      ),
      gpsMinDistanceM:
          _intValue(json['gpsMinDistanceM'] ?? timings['gpsMinDistanceM']),
      healthConnectEnabled: _boolValue(
        modules['healthConnect'] ??
            modules['health_connect'] ??
            json['healthConnectEnabled'],
      ),
      bleEnabled: _boolValue(modules['ble'] ?? json['bleEnabled']),
      uploadEnabled: _boolValue(json['uploadEnabled'] ?? modules['upload']),
      uploadIntervalSeconds: _intValue(
        json['uploadIntervalSeconds'] ?? timings['uploadIntervalSeconds'],
      ),
      uploadMaxChunkSize: _intValue(
          json['uploadMaxChunkSize'] ?? timings['uploadMaxChunkSize']),
      appUpdateEnabled: _boolValue(
        json['appUpdateEnabled'] ??
            appUpdate['enabled'] ??
            modules['appUpdate'] ??
            modules['app_update'],
      ),
      appUpdateMetadataUrl: _nullableTextValue(
        json['appUpdateMetadataUrl'] ??
            appUpdate['metadataUrl'] ??
            appUpdate['metadata_url'],
      ),
      appUpdateCheckIntervalSeconds: _intValue(
        json['appUpdateCheckIntervalSeconds'] ??
            appUpdate['checkIntervalSeconds'] ??
            appUpdate['check_interval_seconds'],
      ),
      appUpdateAutoDownload: _boolValue(
        json['appUpdateAutoDownload'] ??
            appUpdate['autoDownload'] ??
            appUpdate['auto_download'],
      ),
      appUpdateAutoInstall: _boolValue(
        json['appUpdateAutoInstall'] ??
            appUpdate['autoInstall'] ??
            appUpdate['auto_install'],
      ),
      notice: notice.isValid ? notice : null,
    );
  }

  static int _bounded(int? value, int fallback, int min, int max) {
    if (value == null) {
      return fallback;
    }
    if (value < min) {
      return min;
    }
    if (value > max) {
      return max;
    }
    return value;
  }
}

class ServerPolicyApplyResult {
  const ServerPolicyApplyResult({
    required this.prefsState,
    required this.serverSyncState,
    required this.settingsChanged,
    required this.revisionChanged,
    required this.noticeChanged,
    required this.summary,
    this.notice,
  });

  final AppPrefsState prefsState;
  final ServerSyncState serverSyncState;
  final bool settingsChanged;
  final bool revisionChanged;
  final bool noticeChanged;
  final String summary;
  final ServerPolicyNotice? notice;

  bool get changed => settingsChanged || revisionChanged || noticeChanged;
}

class ServerPolicyService {
  ServerPolicyService._();

  static ServerPolicyApplyResult applyBootstrapResponse({
    required AppPrefsState prefsState,
    required ServerSyncState serverSyncState,
    required Map<String, dynamic> response,
  }) {
    final policy = ServerRuntimePolicy.fromBootstrapResponse(response);
    if (!policy.hasIdentity) {
      return ServerPolicyApplyResult(
        prefsState: prefsState,
        serverSyncState: serverSyncState.copyWith(
          lastPolicyStatus: 'missing',
          lastPolicyFetchAtIso: _nowIso(),
        ),
        settingsChanged: false,
        revisionChanged: false,
        noticeChanged: false,
        summary: 'Server policy is missing.',
      );
    }

    final nextSettings = policy.applyTo(prefsState.settings);
    final settingsChanged = _settingsFingerprint(nextSettings) !=
        _settingsFingerprint(prefsState.settings);
    final nextRevision =
        policy.revision.isNotEmpty ? policy.revision : policy.updatedAtIso;
    final revisionChanged = nextRevision.isNotEmpty &&
        nextRevision != serverSyncState.lastPolicyRevision;
    final notice = policy.notice;
    final noticeChanged = notice != null &&
        notice.id.isNotEmpty &&
        notice.id != serverSyncState.lastServerNoticeId;
    final nowIso = _nowIso();

    return ServerPolicyApplyResult(
      prefsState: settingsChanged
          ? prefsState.copyWith(settings: nextSettings)
          : prefsState,
      serverSyncState: serverSyncState.copyWith(
        lastPolicyRevision: nextRevision.isEmpty
            ? serverSyncState.lastPolicyRevision
            : nextRevision,
        lastPolicyStatus: settingsChanged
            ? 'applied'
            : revisionChanged
                ? 'revision_seen'
                : 'unchanged',
        lastPolicyFetchAtIso: nowIso,
        lastPolicyAppliedAtIso:
            settingsChanged || revisionChanged ? nowIso : null,
        lastServerNoticeId: serverSyncState.lastServerNoticeId,
      ),
      settingsChanged: settingsChanged,
      revisionChanged: revisionChanged,
      noticeChanged: noticeChanged,
      summary: settingsChanged || revisionChanged
          ? 'Server policy $nextRevision applied.'
          : 'Server policy unchanged.',
      notice: noticeChanged ? notice : null,
    );
  }

  static String _settingsFingerprint(AppSettings settings) {
    return <Object?>[
      settings.latestSyncSeconds,
      settings.gpsEnabled,
      settings.gpsIntervalSeconds,
      settings.gpsAccuracyTargetM,
      settings.gpsRetryPoorAccuracySeconds,
      settings.gpsMinDistanceM,
      settings.healthConnectEnabled,
      settings.bleEnabled,
      settings.uploadEnabled,
      settings.uploadIntervalSeconds,
      settings.uploadMaxChunkSize,
      settings.appUpdateEnabled,
      settings.appUpdateMetadataUrl,
      settings.appUpdateCheckIntervalSeconds,
      settings.appUpdateAutoDownload,
      settings.appUpdateAutoInstall,
    ].join('|');
  }
}

Map<String, dynamic> _objectValue(Object? value) {
  if (value is Map) {
    return value.cast<String, dynamic>();
  }
  return <String, dynamic>{};
}

String _textValue(Object? value) {
  if (value is String) {
    return value.trim();
  }
  return '';
}

String? _nullableTextValue(Object? value) {
  final text = _textValue(value);
  return text.isEmpty ? null : text;
}

int? _intValue(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.round();
  }
  if (value is String && value.trim().isNotEmpty) {
    final parsed = num.tryParse(value.trim());
    return parsed?.round();
  }
  return null;
}

bool? _boolValue(Object? value) {
  if (value is bool) {
    return value;
  }
  if (value is String) {
    final normalized = value.trim().toLowerCase();
    if (normalized == 'true' || normalized == '1') {
      return true;
    }
    if (normalized == 'false' || normalized == '0') {
      return false;
    }
  }
  return null;
}

String _nowIso() => DateTime.now().toUtc().toIso8601String();
