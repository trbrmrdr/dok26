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
import 'platform_bridge_service.dart';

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
    required this.downloadFingerprint,
    required this.downloadAttemptCount,
    required this.nextAutoDownloadAfterIso,
    required this.lastDownloadProgressAtIso,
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
  final String downloadFingerprint;
  final int downloadAttemptCount;
  final String nextAutoDownloadAfterIso;
  final String lastDownloadProgressAtIso;

  bool get hasLatestBuild => latestVersionCode > 0;
  bool get isBusy => status == 'checking' || status == 'downloading';
  bool get awaitingInstallConfirmation =>
      status == 'awaiting_install_confirmation';
  bool get installNotCompleted => status == 'install_not_completed';
  bool get needsInstallPermission => status == 'needs_install_permission';
  bool get waitingForAutoDownloadRetry => status == 'download_retry_waiting';
  bool get downloadedApkMissing => status == 'downloaded_apk_missing';
  bool get downloadMissingOnServer => status == 'download_missing_on_server';
  bool get canOpenInstaller =>
      awaitingInstallConfirmation || installNotCompleted;
  bool get canStartDownload =>
      updateAvailable &&
      !isBusy &&
      !canOpenInstaller &&
      latestDownloadUrl.trim().isNotEmpty;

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
    String? downloadFingerprint,
    int? downloadAttemptCount,
    String? nextAutoDownloadAfterIso,
    String? lastDownloadProgressAtIso,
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
      downloadFingerprint: downloadFingerprint ?? this.downloadFingerprint,
      downloadAttemptCount: downloadAttemptCount ?? this.downloadAttemptCount,
      nextAutoDownloadAfterIso:
          nextAutoDownloadAfterIso ?? this.nextAutoDownloadAfterIso,
      lastDownloadProgressAtIso:
          lastDownloadProgressAtIso ?? this.lastDownloadProgressAtIso,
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
        'downloadFingerprint': downloadFingerprint,
        'downloadAttemptCount': downloadAttemptCount,
        'nextAutoDownloadAfterIso': nextAutoDownloadAfterIso,
        'lastDownloadProgressAtIso': lastDownloadProgressAtIso,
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
        downloadFingerprint: json['downloadFingerprint'] as String? ?? '',
        downloadAttemptCount: PublishedAndroidApk._readInt(
          json['downloadAttemptCount'],
        ),
        nextAutoDownloadAfterIso:
            json['nextAutoDownloadAfterIso'] as String? ?? '',
        lastDownloadProgressAtIso:
            json['lastDownloadProgressAtIso'] as String? ?? '',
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
        downloadFingerprint: '',
        downloadAttemptCount: 0,
        nextAutoDownloadAfterIso: '',
        lastDownloadProgressAtIso: '',
      );
}

typedef AppUpdateStateListener = void Function(AppUpdateState state);

class AppUpdateService {
  AppUpdateService._();

  static const String _stateKey = 'watch_guard.app_update_state.v1';
  static const int _availableNotificationId = 8811;
  static const int _progressNotificationId = 8814;
  static const Duration _firstAutoDownloadRetryDelay = Duration(minutes: 2);
  static const Duration _nextAutoDownloadRetryDelay = Duration(minutes: 5);
  static const Duration _downloadStallTimeout = Duration(minutes: 6);
  static const Duration _downloadOverallTimeout = Duration(minutes: 20);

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

  static Future<AppUpdateState> loadStateForCurrentInstall({
    required PlatformBridgeService platformBridgeService,
  }) async {
    final state = await loadState();
    return _discardDownloadedApkForInstalledBuildIfNeeded(
      state: state,
      platformBridgeService: platformBridgeService,
      saveState: true,
    );
  }

  static Future<AppUpdateState> checkForUpdate({
    required AppSettings settings,
    required NotificationsLayerContext notificationsContext,
    bool force = false,
    bool allowInstall = false,
    AppUpdateStateListener? onStateChanged,
  }) async {
    Future<AppUpdateState> save(AppUpdateState next) {
      return _save(next, onStateChanged: onStateChanged);
    }

    var state = await loadState();
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return save(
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

    if (!force && _isDownloadStateStale(state)) {
      final nextAttemptCount =
          state.downloadAttemptCount <= 0 ? 1 : state.downloadAttemptCount + 1;
      state = await save(
        state.copyWith(
          status: 'download_retry_waiting',
          message:
              'Previous APK download stopped responding. Next automatic retry in ${_retryDelayForAttempt(nextAttemptCount).inMinutes} min.',
          lastError: 'APK download stalled.',
          installTriggered: false,
          downloadAttemptCount: nextAttemptCount,
          nextAutoDownloadAfterIso: _nextRetryIso(nextAttemptCount),
        ),
      );
    }

    final retryDue = state.waitingForAutoDownloadRetry &&
        !_isRetryWaiting(state.nextAutoDownloadAfterIso);
    final hasActiveUpdateState = state.updateAvailable ||
        state.awaitingInstallConfirmation ||
        state.installNotCompleted ||
        state.needsInstallPermission ||
        state.downloadedApkMissing ||
        state.downloadMissingOnServer;
    if (!force &&
        _isCooldownActive(
          state.lastCheckedAtIso,
          settings.appUpdateCheckIntervalSeconds,
        ) &&
        !retryDue &&
        !hasActiveUpdateState) {
      return state.copyWith(
        status: 'skipped',
        message: 'App update check cooldown is still active.',
      );
    }

    final nowIso = _nowIso();
    state = await save(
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
      final downloadFingerprint = _downloadFingerprint(apk);
      final fingerprintChanged = state.downloadFingerprint.trim().isNotEmpty &&
          state.downloadFingerprint != downloadFingerprint;

      if (!apk.available) {
        return save(
          state.copyWith(
            status: 'up_to_date',
            message: 'Published Android APK is marked unavailable.',
            updateAvailable: false,
            installTriggered: false,
            downloadProgress: 0,
            downloadFingerprint: '',
            downloadAttemptCount: 0,
            nextAutoDownloadAfterIso: '',
            lastDownloadProgressAtIso: '',
          ),
        );
      }

      if (apk.versionCode <= 0) {
        return save(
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
        return save(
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
        await _discardDownloadedApk(
          platformBridgeService: notificationsContext.platformBridgeService,
          fileName: _safeApkFileName(apk.fileName, apk.versionCode),
        );
        await _cancelProgressNotification(notificationsContext);
        return save(
          _installedBuildState(
            latestState,
            completedAtIso: _nowIso(),
          ),
        );
      }

      final installPromptAlreadyOpened = !fingerprintChanged &&
          _installPromptAlreadyOpenedForBuild(state, apk);
      final downloadedFileReady = installPromptAlreadyOpened &&
          await notificationsContext.platformBridgeService.hasDownloadedApk(
            fileName: _safeApkFileName(apk.fileName, apk.versionCode),
          );
      final installNotCompleted = installPromptAlreadyOpened &&
          downloadedFileReady &&
          _installerReturnGraceExpired(state) &&
          currentVersionCode < apk.versionCode;
      var waitingForInstallPermission =
          !fingerprintChanged && state.needsInstallPermission;
      if (waitingForInstallPermission) {
        final runtime =
            await notificationsContext.platformBridgeService.inspectRuntime();
        waitingForInstallPermission = !runtime.apkInstallPermissionGranted;
      }
      final downloadAttemptCount =
          fingerprintChanged ? 0 : state.downloadAttemptCount;
      final nextAutoDownloadAfterIso =
          fingerprintChanged ? '' : state.nextAutoDownloadAfterIso;
      state = await save(
        latestState.copyWith(
          status: waitingForInstallPermission
              ? 'needs_install_permission'
              : installNotCompleted
                  ? 'install_not_completed'
                  : downloadedFileReady
                      ? 'awaiting_install_confirmation'
                      : installPromptAlreadyOpened
                          ? 'downloaded_apk_missing'
                          : 'available',
          message: waitingForInstallPermission
              ? 'Android still blocks APK installation from Watch Guard. Enable "Allow from this source" and then retry the installer.'
              : installNotCompleted
                  ? 'Android installer returned, but current build is still $currentVersionCode. ${apk.versionLabel} is not installed. Confirm the system installer, allow APK installs from Watch Guard, or reinstall if the current app was signed differently.'
                  : downloadedFileReady
                      ? 'Android installer is open or was already opened for ${apk.versionLabel}. Confirm the install in Android; if you returned here, tap open installer again.'
                      : installPromptAlreadyOpened
                          ? 'APK file for ${apk.versionLabel} is no longer on this phone. Download it again.'
                          : 'New Android build available: ${apk.versionLabel} (${apk.fileName}).',
          updateAvailable: true,
          installTriggered: downloadedFileReady,
          downloadProgress: downloadedFileReady ? 100 : 0,
          downloadFingerprint: downloadFingerprint,
          downloadAttemptCount: downloadAttemptCount,
          nextAutoDownloadAfterIso: nextAutoDownloadAfterIso,
          lastDownloadProgressAtIso:
              fingerprintChanged ? '' : state.lastDownloadProgressAtIso,
        ),
      );

      if (settings.notifyAppUpdateAvailable) {
        await NotificationsLayer.notifyEventIfAllowed(
          notificationsContext,
          key: 'app_update_available',
          marker: '${apk.versionCode}:${apk.fileName}',
          title: 'Watch Guard update',
          body:
              'Найдена новая версия ${apk.versionLabel}. ${settings.appUpdateAutoDownload && settings.appUpdateAutoInstall ? 'Скачиваю APK и подготовлю установку.' : 'Открой приложение, чтобы скачать и установить APK.'}',
          notificationId: _availableNotificationId,
          minMinutes: 1,
        );
      }

      if (allowInstall &&
          settings.appUpdateAutoDownload &&
          settings.appUpdateAutoInstall &&
          !downloadedFileReady &&
          !waitingForInstallPermission) {
        if (!force && _isRetryWaiting(state.nextAutoDownloadAfterIso)) {
          return save(
            state.copyWith(
              status: 'download_retry_waiting',
              message:
                  'Previous download failed. Next automatic retry: ${_formatRetryTime(state.nextAutoDownloadAfterIso)}. A newer server APK will start without this wait.',
            ),
          );
        }
        return installApk(
          apk: apk,
          settings: settings,
          notificationsContext: notificationsContext,
          manual: force,
          onStateChanged: onStateChanged,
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
      return save(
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
    AppUpdateStateListener? onStateChanged,
  }) async {
    Future<AppUpdateState> save(AppUpdateState next) {
      return _save(next, onStateChanged: onStateChanged);
    }

    var state = await loadState();
    final currentVersionCode = await _currentInstalledVersionCode();
    if (state.latestVersionCode > 0 &&
        currentVersionCode >= state.latestVersionCode) {
      state = await _discardDownloadedApkForInstalledBuildIfNeeded(
        state: state,
        platformBridgeService: notificationsContext.platformBridgeService,
        saveState: false,
      );
      await _cancelProgressNotification(notificationsContext);
      return save(
        _installedBuildState(state, completedAtIso: _nowIso()),
      );
    }

    if (!state.canOpenInstaller) {
      state = await checkForUpdate(
        settings: settings,
        notificationsContext: notificationsContext,
        force: true,
        allowInstall: false,
        onStateChanged: onStateChanged,
      );
    }

    if (!state.updateAvailable || state.latestDownloadUrl.trim().isEmpty) {
      return checkForUpdate(
        settings: settings,
        notificationsContext: notificationsContext,
        force: true,
        allowInstall: true,
        onStateChanged: onStateChanged,
      );
    }

    final apk = PublishedAndroidApk(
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
    );

    if (state.awaitingInstallConfirmation || state.installNotCompleted) {
      final reopenedState = await _reopenDownloadedInstaller(
        state: state,
        apk: apk,
        notificationsContext: notificationsContext,
        onStateChanged: onStateChanged,
      );
      if (reopenedState != null) {
        return reopenedState;
      }
    }

    return installApk(
      apk: apk,
      settings: settings,
      notificationsContext: notificationsContext,
      manual: true,
      onStateChanged: onStateChanged,
    );
  }

  static Future<AppUpdateState> installApk({
    required PublishedAndroidApk apk,
    required AppSettings settings,
    required NotificationsLayerContext notificationsContext,
    bool manual = false,
    AppUpdateStateListener? onStateChanged,
  }) async {
    Future<AppUpdateState> save(AppUpdateState next) {
      return _save(next, onStateChanged: onStateChanged);
    }

    var state = await loadState();
    final downloadFingerprint = _downloadFingerprint(apk);
    final sameFingerprint = state.downloadFingerprint == downloadFingerprint;
    final previousAttemptCount =
        sameFingerprint ? state.downloadAttemptCount : 0;
    if (!manual &&
        sameFingerprint &&
        _isRetryWaiting(state.nextAutoDownloadAfterIso)) {
      return save(
        state.copyWith(
          status: 'download_retry_waiting',
          message:
              'Automatic download is waiting until ${_formatRetryTime(state.nextAutoDownloadAfterIso)}. A newer server APK will start without this wait.',
        ),
      );
    }
    if (manual &&
        sameFingerprint &&
        !state.awaitingInstallConfirmation &&
        !state.installNotCompleted &&
        _isManualRetryTooSoon(state)) {
      return save(
        state.copyWith(
          message:
              'Manual update retry was ignored because the same APK was just attempted. Wait a few seconds or publish a newer APK.',
        ),
      );
    }

    if (!apk.hasDownloadUrl) {
      final nextAttemptCount = previousAttemptCount + 1;
      final retryDelay = _retryDelayForAttempt(nextAttemptCount);
      return save(
        state.copyWith(
          status: 'download_retry_waiting',
          message:
              'APK download URL is empty. Next automatic retry in ${retryDelay.inMinutes} min.',
          lastError: 'APK download URL is empty.',
          downloadFingerprint: downloadFingerprint,
          downloadAttemptCount: nextAttemptCount,
          nextAutoDownloadAfterIso: _nextRetryIso(nextAttemptCount),
        ),
      );
    }

    final downloadProbeError = await _apkDownloadProbeError(apk);
    if (downloadProbeError != null) {
      final latestApk = await _tryLoadPublishedApk(settings);
      if (latestApk != null &&
          latestApk.available &&
          latestApk.hasDownloadUrl &&
          _downloadFingerprint(latestApk) != downloadFingerprint) {
        await _showSilentUpdateStatusNotification(
          notificationsContext: notificationsContext,
          body: 'Сервер отдал новую сборку. Переключаю загрузку на неё.',
        );
        return installApk(
          apk: latestApk,
          settings: settings,
          notificationsContext: notificationsContext,
          manual: manual,
          onStateChanged: onStateChanged,
        );
      }

      final nextAttemptCount = previousAttemptCount + 1;
      final retryDelay = _retryDelayForAttempt(nextAttemptCount);
      await _showSilentUpdateStatusNotification(
        notificationsContext: notificationsContext,
        body:
            'Файл сборки недоступен на сервере. Следующая попытка через ${retryDelay.inMinutes} мин.',
      );
      return save(
        state.copyWith(
          status: 'download_missing_on_server',
          message:
              'APK file is not available on the server: $downloadProbeError',
          lastError: downloadProbeError,
          updateAvailable: true,
          installTriggered: false,
          latestVersionCode: apk.versionCode,
          latestVersionName: apk.versionName,
          latestFileName: apk.fileName,
          latestDownloadUrl: apk.downloadUrl,
          latestBuiltAtLabel: apk.builtAtLabel,
          latestSha256: apk.sha256,
          downloadProgress: 0,
          downloadFingerprint: downloadFingerprint,
          downloadAttemptCount: nextAttemptCount,
          nextAutoDownloadAfterIso: _nextRetryIso(nextAttemptCount),
          lastDownloadProgressAtIso: _nowIso(),
        ),
      );
    }

    final permissionState = await _requireInstallPermission(
      state: state,
      apk: apk,
      notificationsContext: notificationsContext,
      downloadFingerprint: downloadFingerprint,
      onStateChanged: onStateChanged,
    );
    if (permissionState != null) {
      return permissionState;
    }

    final fileName = _safeApkFileName(apk.fileName, apk.versionCode);
    final nowIso = _nowIso();
    var lastProgressNotification = -1;
    state = await save(
      state.copyWith(
        status: 'downloading',
        message: 'Downloading ${apk.versionLabel}.',
        lastStartedAtIso: nowIso,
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
        downloadFingerprint: downloadFingerprint,
        downloadAttemptCount: previousAttemptCount,
        nextAutoDownloadAfterIso: '',
        lastDownloadProgressAtIso: nowIso,
      ),
    );

    await NotificationsLayer.showProgressNotification(
      notificationsContext,
      title: 'Watch Guard update',
      body: 'Найдена новая версия ${apk.versionLabel}. Начинаю скачивание APK.',
      notificationId: _progressNotificationId,
      progress: 0,
      indeterminate: true,
      ongoing: true,
    );

    try {
      final updater = OtaUpdate();
      final downloadStartedAt = DateTime.now().toUtc();
      await for (final event in updater
          .execute(
            apk.downloadUrl,
            destinationFilename: fileName,
            sha256checksum:
                apk.sha256.trim().isEmpty ? null : apk.sha256.trim(),
          )
          .timeout(
            _downloadStallTimeout,
            onTimeout: (sink) => sink.addError(
              TimeoutException(
                'No APK download progress for ${_downloadStallTimeout.inMinutes} minutes.',
              ),
            ),
          )) {
        if (DateTime.now().toUtc().difference(downloadStartedAt) >
            _downloadOverallTimeout) {
          throw TimeoutException(
            'APK download exceeded ${_downloadOverallTimeout.inMinutes} minutes.',
          );
        }
        switch (event.status) {
          case OtaStatus.DOWNLOADING:
            final progress = int.tryParse(event.value ?? '') ?? 0;
            if (progress <= state.downloadProgress && progress < 100) {
              break;
            }
            state = await save(
              state.copyWith(
                status: 'downloading',
                message: 'Downloading ${apk.versionLabel}: $progress%.',
                downloadProgress: progress.clamp(0, 100),
                lastDownloadProgressAtIso: _nowIso(),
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
            state = await save(
              state.copyWith(
                status: 'awaiting_install_confirmation',
                message:
                    'APK downloaded. Android installer was opened for ${apk.versionLabel}. Confirm Update/Install in Android; Watch Guard will verify the version after you return.',
                downloadProgress: 100,
                installTriggered: true,
                lastCompletedAtIso: _nowIso(),
                downloadAttemptCount: 0,
                nextAutoDownloadAfterIso: '',
                lastDownloadProgressAtIso: _nowIso(),
              ),
            );
            await NotificationsLayer.showProgressNotification(
              notificationsContext,
              title: 'Watch Guard update',
              body:
                  'APK скачан. Нажми уведомление или открой приложение, затем подтверди установку ${apk.versionLabel}.',
              notificationId: _progressNotificationId,
              progress: 100,
              ongoing: false,
            );
            return state;
          case OtaStatus.CANCELED:
            final nextAttemptCount = previousAttemptCount + 1;
            await _showSilentUpdateStatusNotification(
              notificationsContext: notificationsContext,
              body:
                  'Загрузка APK отменена. Автоповтор через ${_retryDelayForAttempt(nextAttemptCount).inMinutes} мин.',
            );
            return save(
              state.copyWith(
                status: 'download_retry_waiting',
                message:
                    'Загрузка APK отменена. Автоповтор через ${_retryDelayForAttempt(nextAttemptCount).inMinutes} мин.',
                lastError: '',
                installTriggered: false,
                downloadAttemptCount: nextAttemptCount,
                nextAutoDownloadAfterIso: _nextRetryIso(nextAttemptCount),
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
      if (error is TimeoutException) {
        await OtaUpdate().cancel();
      }
      final latestApk = await _tryLoadPublishedApk(settings);
      if (latestApk != null &&
          latestApk.available &&
          latestApk.hasDownloadUrl &&
          _downloadFingerprint(latestApk) != downloadFingerprint) {
        await _showSilentUpdateStatusNotification(
          notificationsContext: notificationsContext,
          body: 'Сервер отдал новую сборку. Переключаю загрузку на неё.',
        );
        return installApk(
          apk: latestApk,
          settings: settings,
          notificationsContext: notificationsContext,
          manual: manual,
          onStateChanged: onStateChanged,
        );
      }
      final nextAttemptCount = previousAttemptCount + 1;
      final retryDelay = _retryDelayForAttempt(nextAttemptCount);
      final nextAutoRetryIso = _nextRetryIso(nextAttemptCount);
      state = await save(
        state.copyWith(
          status: 'download_retry_waiting',
          message:
              'App update failed: $error. Next automatic retry in ${retryDelay.inMinutes} min.',
          lastError: '$error',
          downloadAttemptCount: nextAttemptCount,
          nextAutoDownloadAfterIso: nextAutoRetryIso,
          lastDownloadProgressAtIso: _nowIso(),
        ),
      );
      await _showSilentUpdateStatusNotification(
        notificationsContext: notificationsContext,
        body:
            'Загрузка не удалась. Следующая автопопытка через ${retryDelay.inMinutes} мин. Новая сборка пойдёт сразу.',
      );
      return state;
    }
  }

  static Future<AppUpdateState> cancelActiveDownload({
    required NotificationsLayerContext notificationsContext,
    AppUpdateStateListener? onStateChanged,
  }) async {
    await OtaUpdate().cancel();
    final state = await loadState();
    final nextAttemptCount =
        state.downloadAttemptCount <= 0 ? 1 : state.downloadAttemptCount + 1;
    final retryDelay = _retryDelayForAttempt(nextAttemptCount);
    await _showSilentUpdateStatusNotification(
      notificationsContext: notificationsContext,
      body:
          'Загрузка APK остановлена. Автоповтор через ${retryDelay.inMinutes} мин или вручную раньше.',
    );
    return _save(
      state.copyWith(
        status: 'download_retry_waiting',
        message:
            'Загрузка APK остановлена. Автоповтор через ${retryDelay.inMinutes} мин или вручную раньше.',
        lastError: '',
        installTriggered: false,
        downloadAttemptCount: nextAttemptCount,
        nextAutoDownloadAfterIso: _nextRetryIso(nextAttemptCount),
      ),
      onStateChanged: onStateChanged,
    );
  }

  static Future<AppUpdateState?> _reopenDownloadedInstaller({
    required AppUpdateState state,
    required PublishedAndroidApk apk,
    required NotificationsLayerContext notificationsContext,
    AppUpdateStateListener? onStateChanged,
  }) async {
    final permissionState = await _requireInstallPermission(
      state: state,
      apk: apk,
      notificationsContext: notificationsContext,
      downloadFingerprint: _downloadFingerprint(apk),
      onStateChanged: onStateChanged,
    );
    if (permissionState != null) {
      return permissionState;
    }

    final fileName = _safeApkFileName(apk.fileName, apk.versionCode);
    final exists = await notificationsContext.platformBridgeService
        .hasDownloadedApk(fileName: fileName);
    if (!exists) {
      return _save(
        state.copyWith(
          status: 'downloaded_apk_missing',
          message:
              'APK file for ${apk.versionLabel} is no longer on this phone. Download it again.',
          lastError: 'Downloaded APK file is missing on device.',
          updateAvailable: true,
          installTriggered: false,
          downloadProgress: 0,
          lastDownloadProgressAtIso: _nowIso(),
        ),
        onStateChanged: onStateChanged,
      );
    }

    final opened = await notificationsContext.platformBridgeService
        .openDownloadedApkInstaller(
      fileName: fileName,
    );
    if (!opened) {
      return null;
    }

    final nowIso = _nowIso();
    await NotificationsLayer.showProgressNotification(
      notificationsContext,
      title: 'Watch Guard update',
      body:
          'APK уже скачан. Нажми уведомление или открой приложение, затем подтверди установку ${apk.versionLabel}.',
      notificationId: _progressNotificationId,
      progress: 100,
      ongoing: false,
    );
    return _save(
      state.copyWith(
        status: 'awaiting_install_confirmation',
        message:
            'System installer was reopened for ${apk.versionLabel}. Confirm Update/Install in Android, then return to Watch Guard.',
        updateAvailable: true,
        installTriggered: true,
        downloadProgress: 100,
        lastCompletedAtIso: nowIso,
        lastError: '',
        nextAutoDownloadAfterIso: '',
        lastDownloadProgressAtIso: nowIso,
      ),
      onStateChanged: onStateChanged,
    );
  }

  static Future<AppUpdateState?> _requireInstallPermission({
    required AppUpdateState state,
    required PublishedAndroidApk apk,
    required NotificationsLayerContext notificationsContext,
    required String downloadFingerprint,
    AppUpdateStateListener? onStateChanged,
  }) async {
    final runtime =
        await notificationsContext.platformBridgeService.inspectRuntime();
    if (runtime.apkInstallPermissionGranted) {
      return null;
    }

    await _cancelProgressNotification(notificationsContext);
    if (apk.versionCode > 0) {
      await NotificationsLayer.showProgressNotification(
        notificationsContext,
        title: 'Watch Guard update',
        body:
            'Android блокирует установку APK. Включи "Разрешить из этого источника" для Watch Guard и повтори установку.',
        notificationId: _progressNotificationId,
        progress: 0,
        ongoing: false,
      );
    }

    return _save(
      state.copyWith(
        status: 'needs_install_permission',
        message:
            'Android blocks APK installation from Watch Guard. Open "Allow APK installs", enable this source, then tap download/install again.',
        lastError: 'APK install permission is disabled for this source.',
        updateAvailable: true,
        installTriggered: false,
        latestVersionCode: apk.versionCode,
        latestVersionName: apk.versionName,
        latestFileName: apk.fileName,
        latestDownloadUrl: apk.downloadUrl,
        latestBuiltAtLabel: apk.builtAtLabel,
        latestSha256: apk.sha256,
        downloadProgress: 0,
        downloadFingerprint: downloadFingerprint,
        nextAutoDownloadAfterIso: '',
      ),
      onStateChanged: onStateChanged,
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

  static Future<void> _showSilentUpdateStatusNotification({
    required NotificationsLayerContext notificationsContext,
    required String body,
  }) async {
    await NotificationsLayer.showProgressNotification(
      notificationsContext,
      title: 'Watch Guard update',
      body: body,
      notificationId: _progressNotificationId,
      progress: 0,
      ongoing: false,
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

  static Future<PublishedAndroidApk?> _tryLoadPublishedApk(
    AppSettings settings,
  ) async {
    try {
      return await _loadPublishedApk(settings);
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'Failed to refresh APK metadata during download recovery.',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static Future<String?> _apkDownloadProbeError(
    PublishedAndroidApk apk,
  ) async {
    final url = apk.downloadUrl.trim();
    if (url.isEmpty) {
      return 'APK download URL is empty.';
    }
    final Uri uri;
    try {
      uri = Uri.parse(url);
    } catch (error) {
      return 'Invalid APK download URL: $error';
    }
    try {
      final head = await http.head(uri).timeout(const Duration(seconds: 15));
      if (head.statusCode >= 200 && head.statusCode < 400) {
        return null;
      }
      if (head.statusCode != 405 && head.statusCode != 501) {
        return 'APK HTTP ${head.statusCode}: $url';
      }
    } catch (_) {
      // Some static hosts reject HEAD or network stacks fail it. Fall back to
      // a one-byte ranged GET before treating the APK as missing.
    }

    final client = http.Client();
    try {
      final request = http.Request('GET', uri)..headers['Range'] = 'bytes=0-0';
      final response =
          await client.send(request).timeout(const Duration(seconds: 20));
      if (response.statusCode == 200 || response.statusCode == 206) {
        return null;
      }
      return 'APK HTTP ${response.statusCode}: $url';
    } catch (error) {
      return 'APK probe failed: $error';
    } finally {
      client.close();
    }
  }

  static Future<int> _currentInstalledVersionCode() async {
    final current = await PackageInfo.fromPlatform();
    return int.tryParse(current.buildNumber.trim()) ?? 0;
  }

  static Future<AppUpdateState> _discardDownloadedApkForInstalledBuildIfNeeded({
    required AppUpdateState state,
    required PlatformBridgeService platformBridgeService,
    required bool saveState,
  }) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return state;
    }
    if (state.latestVersionCode <= 0) {
      return state;
    }

    final currentVersionCode = await _currentInstalledVersionCodeOrNull();
    if (currentVersionCode == null) {
      return state;
    }
    if (currentVersionCode < state.latestVersionCode) {
      return state;
    }

    await _discardDownloadedApk(
      platformBridgeService: platformBridgeService,
      fileName: _safeApkFileName(
        state.latestFileName,
        state.latestVersionCode,
      ),
    );
    await _cancelProgressNotificationQuietly(platformBridgeService);

    final next = _installedBuildState(state, completedAtIso: _nowIso());
    if (saveState) {
      await AppUpdateService.saveState(next);
    }
    return next;
  }

  static Future<void> _discardDownloadedApk({
    required PlatformBridgeService platformBridgeService,
    required String fileName,
  }) async {
    if (fileName.trim().isEmpty) {
      return;
    }
    try {
      await platformBridgeService.deleteDownloadedApk(fileName: fileName);
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'Failed to delete stale downloaded APK.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<void> _cancelProgressNotificationQuietly(
    PlatformBridgeService platformBridgeService,
  ) async {
    try {
      await platformBridgeService.cancelNotification(
        notificationId: _progressNotificationId,
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'Failed to cancel stale APK update notification.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static AppUpdateState _installedBuildState(
    AppUpdateState state, {
    required String completedAtIso,
  }) {
    return state.copyWith(
      status: 'up_to_date',
      message: '',
      lastError: '',
      updateAvailable: false,
      installTriggered: false,
      downloadProgress: 0,
      lastCompletedAtIso: completedAtIso,
      downloadFingerprint: '',
      downloadAttemptCount: 0,
      nextAutoDownloadAfterIso: '',
      lastDownloadProgressAtIso: '',
    );
  }

  static Future<int?> _currentInstalledVersionCodeOrNull() async {
    try {
      return await _currentInstalledVersionCode();
    } catch (error, stackTrace) {
      runtimeLog(
        'update',
        'Failed to read installed version while cleaning APK update state.',
        error: error,
        stackTrace: stackTrace,
      );
      return null;
    }
  }

  static bool _isCooldownActive(String lastCheckedAtIso, int intervalSeconds) {
    final parsed = DateTime.tryParse(lastCheckedAtIso);
    if (parsed == null) {
      return false;
    }
    final elapsed = DateTime.now().toUtc().difference(parsed.toUtc());
    return elapsed < Duration(seconds: intervalSeconds.clamp(30, 86400));
  }

  static bool _isRetryWaiting(String nextRetryIso) {
    final parsed = DateTime.tryParse(nextRetryIso);
    if (parsed == null) {
      return false;
    }
    return DateTime.now().toUtc().isBefore(parsed.toUtc());
  }

  static bool _isDownloadStateStale(AppUpdateState state) {
    if (state.status != 'downloading') {
      return false;
    }
    final lastProgress = DateTime.tryParse(state.lastDownloadProgressAtIso) ??
        DateTime.tryParse(state.lastStartedAtIso);
    if (lastProgress == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(lastProgress.toUtc()) >
        _downloadStallTimeout;
  }

  static bool _isManualRetryTooSoon(AppUpdateState state) {
    final candidates = <DateTime>[];
    final startedAt = DateTime.tryParse(state.lastStartedAtIso);
    final completedAt = DateTime.tryParse(state.lastCompletedAtIso);
    if (startedAt != null) {
      candidates.add(startedAt.toUtc());
    }
    if (completedAt != null) {
      candidates.add(completedAt.toUtc());
    }
    if (candidates.isEmpty) {
      return false;
    }
    var latest = candidates.first;
    for (final candidate in candidates.skip(1)) {
      if (candidate.isAfter(latest)) {
        latest = candidate;
      }
    }
    return DateTime.now().toUtc().difference(latest) <
        const Duration(seconds: 30);
  }

  static Duration _retryDelayForAttempt(int attemptCount) {
    if (attemptCount <= 1) {
      return _firstAutoDownloadRetryDelay;
    }
    return _nextAutoDownloadRetryDelay;
  }

  static String _nextRetryIso(int attemptCount) {
    return DateTime.now()
        .toUtc()
        .add(_retryDelayForAttempt(attemptCount))
        .toIso8601String();
  }

  static String _formatRetryTime(String nextRetryIso) {
    final parsed = DateTime.tryParse(nextRetryIso);
    if (parsed == null) {
      return 'later';
    }
    final local = parsed.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.hour)}:${two(local.minute)}';
  }

  static String _downloadFingerprint(PublishedAndroidApk apk) {
    return <String>[
      apk.versionCode.toString(),
      apk.fileName.trim(),
      apk.downloadUrl.trim(),
      apk.sha256.trim().toLowerCase(),
    ].join('|');
  }

  static bool _installPromptAlreadyOpenedForBuild(
    AppUpdateState state,
    PublishedAndroidApk apk,
  ) {
    if (!state.installTriggered || state.latestVersionCode != apk.versionCode) {
      return false;
    }

    final previousFile = state.latestFileName.trim();
    final nextFile = apk.fileName.trim();
    if (previousFile.isNotEmpty &&
        nextFile.isNotEmpty &&
        previousFile != nextFile) {
      return false;
    }

    final previousUrl = state.latestDownloadUrl.trim();
    final nextUrl = apk.downloadUrl.trim();
    if (previousUrl.isNotEmpty &&
        nextUrl.isNotEmpty &&
        previousUrl != nextUrl) {
      return false;
    }

    final previousSha = state.latestSha256.trim().toLowerCase();
    final nextSha = apk.sha256.trim().toLowerCase();
    if (previousSha.isNotEmpty &&
        nextSha.isNotEmpty &&
        previousSha != nextSha) {
      return false;
    }

    return true;
  }

  static bool _installerReturnGraceExpired(AppUpdateState state) {
    final installerOpenedAt = DateTime.tryParse(state.lastCompletedAtIso);
    if (installerOpenedAt == null) {
      return false;
    }
    return DateTime.now().toUtc().difference(installerOpenedAt.toUtc()) >
        const Duration(seconds: 12);
  }

  static String _safeApkFileName(String fileName, int versionCode) {
    final trimmed = fileName.trim();
    final fallback = 'watch_guard_update_$versionCode.apk';
    final value = trimmed.isEmpty ? fallback : trimmed;
    return value
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
  }

  static Future<AppUpdateState> _save(
    AppUpdateState state, {
    AppUpdateStateListener? onStateChanged,
  }) async {
    await saveState(state);
    onStateChanged?.call(state);
    return state;
  }

  static String _nowIso() => DateTime.now().toUtc().toIso8601String();
}
