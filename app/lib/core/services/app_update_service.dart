import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:ota_update/ota_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../layers/notifications_layer.dart';
import '../models/forms.dart';
import '../runtime/runtime_log.dart';
import 'app_environment.dart';

class PublishedAndroidApk {
  const PublishedAndroidApk({
    required this.available,
    required this.applicationId,
    required this.versionCode,
    required this.versionName,
    required this.fileName,
    required this.downloadPath,
    required this.downloadUrl,
    required this.builtAtIso,
    required this.builtAtLabel,
    required this.sizeBytes,
    required this.sha256,
    required this.channel,
    required this.releaseNotes,
    required this.mandatory,
  });

  final bool available;
  final String applicationId;
  final int versionCode;
  final String versionName;
  final String fileName;
  final String downloadPath;
  final String downloadUrl;
  final String builtAtIso;
  final String builtAtLabel;
  final int sizeBytes;
  final String sha256;
  final String channel;
  final String releaseNotes;
  final bool mandatory;

  String get versionLabel {
    final name = versionName.trim();
    if (name.isEmpty) {
      return 'build $versionCode';
    }
    return 'v$name+$versionCode';
  }

  bool get hasDownloadUrl => downloadUrl.trim().isNotEmpty;

  factory PublishedAndroidApk.fromJson(Map<String, dynamic> json) {
    final downloadPath = json['downloadPath'] as String? ?? '';
    final explicitDownloadUrl = json['downloadUrl'] as String? ?? '';
    final versionCode = _readInt(json['versionCode']);
    return PublishedAndroidApk(
      available: json['available'] == true,
      applicationId: json['applicationId'] as String? ?? '',
      versionCode: versionCode,
      versionName: json['versionName'] as String? ?? '',
      fileName: json['fileName'] as String? ?? '',
      downloadPath: downloadPath,
      downloadUrl: explicitDownloadUrl.trim().isNotEmpty
          ? explicitDownloadUrl.trim()
          : AppEnvironment.resolveSiteUrl(downloadPath),
      builtAtIso: json['builtAtIso'] as String? ?? '',
      builtAtLabel: json['builtAtLabel'] as String? ?? '',
      sizeBytes: _readInt(json['sizeBytes']),
      sha256: json['sha256'] as String? ?? '',
      channel: json['channel'] as String? ?? 'dev',
      releaseNotes: json['releaseNotes'] as String? ?? '',
      mandatory: json['mandatory'] == true,
    );
  }

  static int _readInt(Object? value) {
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    if (value is String) {
      return int.tryParse(value.trim()) ?? 0;
    }
    return 0;
  }
}

class AppUpdateState {
  const AppUpdateState({
    required this.status,
    required this.message,
    required this.lastCheckedAtIso,
    required this.lastStartedAtIso,
    required this.lastCompletedAtIso,
    required this.lastError,
    required this.updateAvailable,
    required this.installTriggered,
    required this.latestVersionCode,
    required this.latestVersionName,
    required this.latestFileName,
    required this.latestDownloadUrl,
    required this.latestBuiltAtLabel,
    required this.latestSha256,
    required this.downloadProgress,
  });

  final String status;
  final String message;
  final String lastCheckedAtIso;
  final String lastStartedAtIso;
  final String lastCompletedAtIso;
  final String lastError;
  final bool updateAvailable;
  final bool installTriggered;
  final int latestVersionCode;
  final String latestVersionName;
  final String latestFileName;
  final String latestDownloadUrl;
  final String latestBuiltAtLabel;
  final String latestSha256;
  final int downloadProgress;

  bool get hasLatestBuild => latestVersionCode > 0;
  bool get isBusy => status == 'checking' || status == 'downloading';

  String get latestVersionLabel {
    if (latestVersionCode <= 0) {
      return '';
    }
    if (latestVersionName.trim().isEmpty) {
      return 'build $latestVersionCode';
    }
    return 'v$latestVersionName+$latestVersionCode';
  }

  AppUpdateState copyWith({
    String? status,
    String? message,
    String? lastCheckedAtIso,
    String? lastStartedAtIso,
    String? lastCompletedAtIso,
    String? lastError,
    bool? updateAvailable,
    bool? installTriggered,
    int? latestVersionCode,
    String? latestVersionName,
    String? latestFileName,
    String? latestDownloadUrl,
    String? latestBuiltAtLabel,
    String? latestSha256,
    int? downloadProgress,
  }) {
    return AppUpdateState(
      status: status ?? this.status,
      message: message ?? this.message,
      lastCheckedAtIso: lastCheckedAtIso ?? this.lastCheckedAtIso,
      lastStartedAtIso: lastStartedAtIso ?? this.lastStartedAtIso,
      lastCompletedAtIso: lastCompletedAtIso ?? this.lastCompletedAtIso,
      lastError: lastError ?? this.lastError,
      updateAvailable: updateAvailable ?? this.updateAvailable,
      installTriggered: installTriggered ?? this.installTriggered,
      latestVersionCode: latestVersionCode ?? this.latestVersionCode,
      latestVersionName: latestVersionName ?? this.latestVersionName,
      latestFileName: latestFileName ?? this.latestFileName,
      latestDownloadUrl: latestDownloadUrl ?? this.latestDownloadUrl,
      latestBuiltAtLabel: latestBuiltAtLabel ?? this.latestBuiltAtLabel,
      latestSha256: latestSha256 ?? this.latestSha256,
      downloadProgress: downloadProgress ?? this.downloadProgress,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'status': status,
        'message': message,
        'lastCheckedAtIso': lastCheckedAtIso,
        'lastStartedAtIso': lastStartedAtIso,
        'lastCompletedAtIso': lastCompletedAtIso,
        'lastError': lastError,
        'updateAvailable': updateAvailable,
        'installTriggered': installTriggered,
        'latestVersionCode': latestVersionCode,
        'latestVersionName': latestVersionName,
        'latestFileName': latestFileName,
        'latestDownloadUrl': latestDownloadUrl,
        'latestBuiltAtLabel': latestBuiltAtLabel,
        'latestSha256': latestSha256,
        'downloadProgress': downloadProgress,
      };

  factory AppUpdateState.fromJson(Map<String, dynamic> json) => AppUpdateState(
        status: json['status'] as String? ?? 'idle',
        message: json['message'] as String? ?? '',
        lastCheckedAtIso: json['lastCheckedAtIso'] as String? ?? '',
        lastStartedAtIso: json['lastStartedAtIso'] as String? ?? '',
        lastCompletedAtIso: json['lastCompletedAtIso'] as String? ?? '',
        lastError: json['lastError'] as String? ?? '',
        updateAvailable: json['updateAvailable'] == true,
        installTriggered: json['installTriggered'] == true,
        latestVersionCode:
            PublishedAndroidApk._readInt(json['latestVersionCode']),
        latestVersionName: json['latestVersionName'] as String? ?? '',
        latestFileName: json['latestFileName'] as String? ?? '',
        latestDownloadUrl: json['latestDownloadUrl'] as String? ?? '',
        latestBuiltAtLabel: json['latestBuiltAtLabel'] as String? ?? '',
        latestSha256: json['latestSha256'] as String? ?? '',
        downloadProgress: PublishedAndroidApk._readInt(
          json['downloadProgress'],
        ),
      );

  factory AppUpdateState.empty() => const AppUpdateState(
        status: 'idle',
        message: '',
        lastCheckedAtIso: '',
        lastStartedAtIso: '',
        lastCompletedAtIso: '',
        lastError: '',
        updateAvailable: false,
        installTriggered: false,
        latestVersionCode: 0,
        latestVersionName: '',
        latestFileName: '',
        latestDownloadUrl: '',
        latestBuiltAtLabel: '',
        latestSha256: '',
        downloadProgress: 0,
      );
}

class AppUpdateService {
  AppUpdateService._();

  static const String _stateKey = 'watch_guard.app_update_state.v1';
  static const int _availableNotificationId = 8811;
  static const int _progressNotificationId = 8812;

  static Future<AppUpdateState> loadState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_stateKey);
    if (raw == null || raw.isEmpty) {
      return AppUpdateState.empty();
    }
    return AppUpdateState.fromJson(
      (jsonDecode(raw) as Map<dynamic, dynamic>).cast<String, dynamic>(),
    );
  }

  static Future<void> saveState(AppUpdateState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_stateKey, jsonEncode(state.toJson()));
  }

  static Future<AppUpdateState> checkForUpdate({
    required AppSettings settings,
    required NotificationsLayerContext notificationsContext,
    bool force = false,
    bool allowInstall = false,
  }) async {
    var state = await loadState();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return _save(
        state.copyWith(
          status: 'skipped',
          message: 'Android APK updates are skipped on this platform.',
          updateAvailable: false,
          installTriggered: false,
        ),
      );
    }

    if (!settings.appUpdateEnabled && !force) {
      return state.copyWith(
        status: 'skipped',
        message: 'App update checks are disabled by local settings.',
      );
    }

    if (!force &&
        _isCooldownActive(
          state.lastCheckedAtIso,
          settings.appUpdateCheckIntervalSeconds,
        )) {
      return state.copyWith(
        status: 'skipped',
        message: 'App update check cooldown is still active.',
      );
    }

    final nowIso = _nowIso();
    state = await _save(
      state.copyWith(
        status: 'checking',
        message: 'Checking Android APK metadata.',
        lastCheckedAtIso: nowIso,
        lastError: '',
      ),
    );

    try {
      final current = await PackageInfo.fromPlatform();
      final currentVersionCode = int.tryParse(current.buildNumber.trim()) ?? 0;
      final currentPackageName = current.packageName.trim();
      final apk = await _loadPublishedApk(settings);

      if (!apk.available) {
        return _save(
          state.copyWith(
            status: 'up_to_date',
            message: 'Published Android APK is marked unavailable.',
            updateAvailable: false,
            installTriggered: false,
            downloadProgress: 0,
          ),
        );
      }

      if (apk.versionCode <= 0) {
        return _save(
          state.copyWith(
            status: 'failed',
            message: 'APK metadata does not contain versionCode.',
            lastError: 'Missing versionCode in android-apk.json.',
            updateAvailable: false,
            installTriggered: false,
          ),
        );
      }

      if (apk.applicationId.trim().isNotEmpty &&
          apk.applicationId.trim() != currentPackageName) {
        return _save(
          state.copyWith(
            status: 'failed',
            message:
                'APK package mismatch: ${apk.applicationId} != $currentPackageName.',
            lastError:
                'Published APK applicationId does not match installed package.',
            updateAvailable: false,
            installTriggered: false,
          ),
        );
      }

      final latestState = state.copyWith(
        latestVersionCode: apk.versionCode,
        latestVersionName: apk.versionName,
        latestFileName: apk.fileName,
        latestDownloadUrl: apk.downloadUrl,
        latestBuiltAtLabel: apk.builtAtLabel,
        latestSha256: apk.sha256,
      );

      if (apk.versionCode <= currentVersionCode) {
        return _save(
          latestState.copyWith(
            status: 'up_to_date',
            message:
                'Current build $currentVersionCode is up to date against ${apk.versionCode}.',
            updateAvailable: false,
            installTriggered: false,
            downloadProgress: 0,
            lastCompletedAtIso: _nowIso(),
          ),
        );
      }

      state = await _save(
        latestState.copyWith(
          status: 'available',
          message:
              'New Android build available: ${apk.versionLabel} (${apk.fileName}).',
          updateAvailable: true,
          installTriggered: false,
          downloadProgress: 0,
        ),
      );

      if (settings.notifyAppUpdateAvailable) {
        await NotificationsLayer.notifyEventIfAllowed(
          notificationsContext,
          key: 'app_update_available',
          marker: '${apk.versionCode}:${apk.fileName}',
          title: 'Watch Guard update',
          body:
              'Доступна новая версия ${apk.versionLabel}. ${settings.appUpdateAutoDownload && settings.appUpdateAutoInstall ? 'Начинаю загрузку и открою установку.' : 'Открой приложение, чтобы установить APK.'}',
          notificationId: _availableNotificationId,
          minMinutes: 1,
        );
      }

      if (allowInstall &&
          settings.appUpdateAutoDownload &&
          settings.appUpdateAutoInstall) {
        return installApk(
          apk: apk,
          settings: settings,
          notificationsContext: notificationsContext,
        );
      }

      return state;
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'App update check failed.',
        error: error,
        stackTrace: stackTrace,
      );
      return _save(
        state.copyWith(
          status: 'failed',
          message: 'App update check failed: $error',
          lastError: '$error',
          updateAvailable: state.updateAvailable,
        ),
      );
    }
  }

  static Future<AppUpdateState> installLatest({
    required AppSettings settings,
    required NotificationsLayerContext notificationsContext,
  }) async {
    final state = await loadState();
    if (!state.updateAvailable || state.latestDownloadUrl.trim().isEmpty) {
      return checkForUpdate(
        settings: settings,
        notificationsContext: notificationsContext,
        force: true,
        allowInstall: true,
      );
    }

    return installApk(
      apk: PublishedAndroidApk(
        available: true,
        applicationId: '',
        versionCode: state.latestVersionCode,
        versionName: state.latestVersionName,
        fileName: state.latestFileName,
        downloadPath: '',
        downloadUrl: state.latestDownloadUrl,
        builtAtIso: '',
        builtAtLabel: state.latestBuiltAtLabel,
        sizeBytes: 0,
        sha256: state.latestSha256,
        channel: 'dev',
        releaseNotes: '',
        mandatory: false,
      ),
      settings: settings,
      notificationsContext: notificationsContext,
    );
  }

  static Future<AppUpdateState> installApk({
    required PublishedAndroidApk apk,
    required AppSettings settings,
    required NotificationsLayerContext notificationsContext,
  }) async {
    var state = await loadState();
    if (!apk.hasDownloadUrl) {
      return _save(
        state.copyWith(
          status: 'failed',
          message: 'APK download URL is empty.',
          lastError: 'APK download URL is empty.',
        ),
      );
    }

    final fileName = _safeApkFileName(apk.fileName, apk.versionCode);
    var lastProgressNotification = -1;
    state = await _save(
      state.copyWith(
        status: 'downloading',
        message: 'Downloading ${apk.versionLabel}.',
        lastStartedAtIso: _nowIso(),
        lastError: '',
        updateAvailable: true,
        installTriggered: false,
        latestVersionCode: apk.versionCode,
        latestVersionName: apk.versionName,
        latestFileName: apk.fileName,
        latestDownloadUrl: apk.downloadUrl,
        latestBuiltAtLabel: apk.builtAtLabel,
        latestSha256: apk.sha256,
        downloadProgress: 0,
      ),
    );

    await NotificationsLayer.showProgressNotification(
      notificationsContext,
      title: 'Watch Guard update',
      body: 'Подготовка загрузки ${apk.versionLabel}...',
      notificationId: _progressNotificationId,
      progress: 0,
      indeterminate: true,
      ongoing: true,
    );

    try {
      await for (final event in OtaUpdate().execute(
        apk.downloadUrl,
        destinationFilename: fileName,
        sha256checksum: apk.sha256.trim().isEmpty ? null : apk.sha256.trim(),
      )) {
        switch (event.status) {
          case OtaStatus.DOWNLOADING:
            final progress = int.tryParse(event.value ?? '') ?? 0;
            if (progress <= state.downloadProgress && progress < 100) {
              break;
            }
            state = await _save(
              state.copyWith(
                status: 'downloading',
                message: 'Downloading ${apk.versionLabel}: $progress%.',
                downloadProgress: progress.clamp(0, 100),
              ),
            );
            if (progress != lastProgressNotification) {
              lastProgressNotification = progress;
              await _showDownloadProgressNotification(
                notificationsContext: notificationsContext,
                apk: apk,
                progress: progress,
              );
            }
            break;
          case OtaStatus.INSTALLING:
            state = await _save(
              state.copyWith(
                status: 'installing',
                message:
                    'APK downloaded. Android installer was opened for ${apk.versionLabel}.',
                downloadProgress: 100,
                installTriggered: true,
                lastCompletedAtIso: _nowIso(),
              ),
            );
            await NotificationsLayer.showProgressNotification(
              notificationsContext,
              title: 'Watch Guard update',
              body:
                  'APK скачан. Подтверди установку ${apk.versionLabel} в системном окне Android.',
              notificationId: _progressNotificationId,
              progress: 100,
              ongoing: false,
            );
            return state;
          case OtaStatus.CANCELED:
            await _cancelProgressNotification(notificationsContext);
            return _save(
              state.copyWith(
                status: 'canceled',
                message: 'Загрузка APK отменена.',
                lastError: '',
                installTriggered: false,
              ),
            );
          case OtaStatus.ALREADY_RUNNING_ERROR:
          case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
          case OtaStatus.INTERNAL_ERROR:
          case OtaStatus.DOWNLOAD_ERROR:
          case OtaStatus.CHECKSUM_ERROR:
            throw StateError('${event.status.name}: ${event.value ?? ''}');
        }
      }
      return state;
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'App update download/install failed.',
        error: error,
        stackTrace: stackTrace,
      );
      await _cancelProgressNotification(notificationsContext);
      state = await _save(
        state.copyWith(
          status: 'failed',
          message: 'App update failed: $error',
          lastError: '$error',
        ),
      );
      if (settings.notifyAppUpdateProgress) {
        await NotificationsLayer.showLocalNotification(
          notificationsContext,
          title: 'Watch Guard update',
          body:
              'Не удалось скачать или открыть установку новой версии. Проверь доступ "Install unknown apps" и повтори.',
          notificationId: _progressNotificationId,
        );
      }
      return state;
    }
  }

  static Future<AppUpdateState> cancelActiveDownload({
    required NotificationsLayerContext notificationsContext,
  }) async {
    await OtaUpdate().cancel();
    await _cancelProgressNotification(notificationsContext);
    final state = await loadState();
    return _save(
      state.copyWith(
        status: 'canceled',
        message: 'Загрузка APK отменена пользователем.',
        lastError: '',
        installTriggered: false,
      ),
    );
  }

  static Future<void> _showDownloadProgressNotification({
    required NotificationsLayerContext notificationsContext,
    required PublishedAndroidApk apk,
    required int progress,
  }) async {
    final normalizedProgress = progress.clamp(0, 100);
    await NotificationsLayer.showProgressNotification(
      notificationsContext,
      title: 'Watch Guard update',
      body: 'Скачивается ${apk.versionLabel}: $normalizedProgress%.',
      notificationId: _progressNotificationId,
      progress: normalizedProgress,
      ongoing: normalizedProgress < 100,
    );
  }

  static Future<void> _cancelProgressNotification(
    NotificationsLayerContext notificationsContext,
  ) {
    return NotificationsLayer.cancelNotification(
      notificationsContext,
      notificationId: _progressNotificationId,
    );
  }

  static Future<PublishedAndroidApk> _loadPublishedApk(
    AppSettings settings,
  ) async {
    final metadataUrl =
        AppEnvironment.effectiveApkMetadataUrl(settings.appUpdateMetadataUrl);
    final uri = Uri.parse(metadataUrl);
    final cacheBustUri = uri.replace(
      queryParameters: <String, String>{
        ...uri.queryParameters,
        'v': DateTime.now().millisecondsSinceEpoch.toString(),
      },
    );
    final response = await http.get(cacheBustUri);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'APK metadata HTTP ${response.statusCode}: ${cacheBustUri.toString()}',
      );
    }
    return PublishedAndroidApk.fromJson(
      (jsonDecode(response.body) as Map<dynamic, dynamic>)
          .cast<String, dynamic>(),
    );
  }

  static bool _isCooldownActive(String lastCheckedAtIso, int intervalSeconds) {
    final parsed = DateTime.tryParse(lastCheckedAtIso);
    if (parsed == null) {
      return false;
    }
    final elapsed = DateTime.now().toUtc().difference(parsed.toUtc());
    return elapsed < Duration(seconds: intervalSeconds.clamp(30, 86400));
  }

  static String _safeApkFileName(String fileName, int versionCode) {
    final trimmed = fileName.trim();
    final fallback = 'watch_guard_update_$versionCode.apk';
    final value = trimmed.isEmpty ? fallback : trimmed;
    return value
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  static Future<AppUpdateState> _save(AppUpdateState state) async {
    await saveState(state);
    return state;
  }

  static String _nowIso() => DateTime.now().toUtc().toIso8601String();
}
