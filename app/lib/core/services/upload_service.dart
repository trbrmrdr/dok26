import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../layers/storage_layer.dart';
import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/platform_bridge_models.dart';
import '../models/server_sync_state.dart';
import '../runtime/app_debug_console.dart';
import '../runtime/runtime_log.dart';
import 'app_environment.dart';
import 'local_cache_service.dart';
import 'platform_bridge_service.dart';

class UploadRunResult {
  const UploadRunResult({
    required this.status,
    required this.message,
    required this.locationRows,
    required this.healthRows,
    required this.deviceStateRows,
    required this.runtimeLogRows,
    this.serverDeviceId,
    this.lastError,
    this.bootstrapStatus,
    this.bootstrapResponse,
    this.lastUploadedChunkKeys = const <String>[],
  });

  final String status;
  final String message;
  final int locationRows;
  final int healthRows;
  final int deviceStateRows;
  final int runtimeLogRows;
  final String? serverDeviceId;
  final String? lastError;
  final String? bootstrapStatus;
  final Map<String, dynamic>? bootstrapResponse;
  final List<String> lastUploadedChunkKeys;

  bool get didUpload =>
      locationRows > 0 ||
      healthRows > 0 ||
      deviceStateRows > 0 ||
      runtimeLogRows > 0;
  bool get isSuccess => status == 'ok' || status == 'skipped';

  factory UploadRunResult.skipped(String message) => UploadRunResult(
        status: 'skipped',
        message: message,
        locationRows: 0,
        healthRows: 0,
        deviceStateRows: 0,
        runtimeLogRows: 0,
      );

  factory UploadRunResult.failed(
    String message, {
    String? serverDeviceId,
    String? lastError,
    int locationRows = 0,
    int healthRows = 0,
    int deviceStateRows = 0,
    int runtimeLogRows = 0,
    List<String> lastUploadedChunkKeys = const <String>[],
  }) =>
      UploadRunResult(
        status: 'failed',
        message: message,
        locationRows: locationRows,
        healthRows: healthRows,
        deviceStateRows: deviceStateRows,
        runtimeLogRows: runtimeLogRows,
        serverDeviceId: serverDeviceId,
        lastError: lastError,
        lastUploadedChunkKeys: lastUploadedChunkKeys,
      );
}

class UploadService {
  UploadService._();

  static const Duration _uploadDrainYieldDelay = Duration(milliseconds: 50);

  static Future<UploadRunResult> checkServerConnection({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
  }) async {
    return refreshServerBootstrap(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
    );
  }

  static Future<UploadRunResult> refreshServerBootstrap({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
  }) async {
    final settings = prefsState.settings;
    final serverBaseUrl =
        AppEnvironment.effectiveServerBaseUrl(settings.serverBaseUrl);
    if (serverBaseUrl.isEmpty) {
      return UploadRunResult.failed(
        'Server is not configured.',
        lastError: 'Server is not configured.',
      );
    }

    try {
      final headers = _headers();
      final registered = await _resolveServerDeviceForUpload(
        serverBaseUrl: serverBaseUrl,
        headers: headers,
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
      );
      var state = registered.serverSyncState;
      var bootstrap = registered.bootstrapResponse;
      if (!registered.didRegister && state.serverDeviceId.trim().isNotEmpty) {
        await _syncPhoneIdentityToServer(
          serverBaseUrl: serverBaseUrl,
          headers: headers,
          serverDeviceId: state.serverDeviceId,
        );
      }
      if (bootstrap == null && state.serverDeviceId.trim().isNotEmpty) {
        bootstrap = await _getJson(
          serverBaseUrl: serverBaseUrl,
          path: '/mobile/devices/${state.serverDeviceId}/bootstrap',
          headers: headers,
        );
        state = _applyBootstrapResponse(state, bootstrap);
        await StorageLayer.saveServerSyncState(state);
      }
      return UploadRunResult(
        status: 'ok',
        message: 'Server check ok. Device ${state.serverDeviceId} synced.',
        locationRows: 0,
        healthRows: 0,
        deviceStateRows: 0,
        runtimeLogRows: 0,
        serverDeviceId: state.serverDeviceId,
        bootstrapStatus: state.lastBootstrapStatus,
        bootstrapResponse: bootstrap,
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Server check failed.',
        error: error,
        stackTrace: stackTrace,
      );
      await _updateServerSyncState(
        (state) => state.copyWith(
          lastUploadStatus: 'failed',
          lastUploadError: 'Server check failed: $error',
          lastUploadAtIso: _nowIso(),
        ),
      );
      return UploadRunResult.failed(
        'Server check failed: $error',
        lastError: '$error',
      );
    }
  }

  static Future<UploadRunResult> uploadDueChunks({
    required StorageLayerContext storageContext,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    bool force = false,
  }) async {
    var uploadPasses = 0;
    var locationRows = 0;
    var healthRows = 0;
    var deviceStateRows = 0;
    var runtimeLogRows = 0;
    var uploadedChunkKeys = <String>[];
    String? serverDeviceId;
    String? bootstrapStatus;
    var lastResult = UploadRunResult.skipped('No pending rows to upload.');

    while (true) {
      final result = await _uploadDueChunkPass(
        storageContext: storageContext,
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
        force: force,
      );
      lastResult = result;
      serverDeviceId = result.serverDeviceId ?? serverDeviceId;
      bootstrapStatus = result.bootstrapStatus ?? bootstrapStatus;
      uploadedChunkKeys = <String>[
        ...uploadedChunkKeys,
        ...result.lastUploadedChunkKeys,
      ];
      locationRows += result.locationRows;
      healthRows += result.healthRows;
      deviceStateRows += result.deviceStateRows;
      runtimeLogRows += result.runtimeLogRows;
      if (result.didUpload) {
        uploadPasses += 1;
      }
      if (result.status == 'failed') {
        return UploadRunResult.failed(
          'Upload stopped after $uploadPasses successful pass(es): ${result.lastError ?? result.message}',
          serverDeviceId: serverDeviceId,
          lastError: result.lastError ?? result.message,
          locationRows: locationRows,
          healthRows: healthRows,
          deviceStateRows: deviceStateRows,
          runtimeLogRows: runtimeLogRows,
          lastUploadedChunkKeys: uploadedChunkKeys,
        );
      }
      if (!result.didUpload) {
        break;
      }
      await Future<void>.delayed(_uploadDrainYieldDelay);
    }

    if (locationRows > 0 ||
        healthRows > 0 ||
        deviceStateRows > 0 ||
        runtimeLogRows > 0) {
      return UploadRunResult(
        status: 'ok',
        message:
            'Uploaded location=$locationRows health=$healthRows device_state=$deviceStateRows runtime_logs=$runtimeLogRows rows in $uploadPasses pass(es); queue drained.',
        locationRows: locationRows,
        healthRows: healthRows,
        deviceStateRows: deviceStateRows,
        runtimeLogRows: runtimeLogRows,
        serverDeviceId: serverDeviceId,
        bootstrapStatus: bootstrapStatus,
        lastUploadedChunkKeys: uploadedChunkKeys,
      );
    }

    return lastResult;
  }

  static Future<UploadRunResult> _uploadDueChunkPass({
    required StorageLayerContext storageContext,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    bool force = false,
  }) async {
    final settings = prefsState.settings;
    final serverBaseUrl =
        AppEnvironment.effectiveServerBaseUrl(settings.serverBaseUrl);
    if (!settings.uploadEnabled) {
      return UploadRunResult.skipped('Upload disabled by local settings.');
    }
    if (serverBaseUrl.isEmpty) {
      return UploadRunResult.skipped(
          'Server is not configured; keeping local queue.');
    }

    final maxChunkSize = _bounded(settings.uploadMaxChunkSize, minValue: 1);
    final effectiveMaxChunkSize = min(30, maxChunkSize);

    var uploadedLocations = 0;
    var uploadedHealth = 0;
    var uploadedDeviceStates = 0;
    var uploadedRuntimeLogs = 0;
    var serverDeviceId = '';
    final uploadedChunkKeys = <String>[];
    final uploadErrors = <String>[];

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
      final runtimeLogs = await RuntimeLogStore.loadPending(
        limit: effectiveMaxChunkSize,
      );

      final emptyVitalIds = vitals
          .where((item) => !_isUploadableVital(item))
          .map((item) => item.id)
          .toList(growable: false);
      if (emptyVitalIds.isNotEmpty) {
        await StorageLayer.markVitalsUploaded(storageContext, emptyVitalIds);
      }
      final healthItems = _buildHealthItems(
        vitals.where(_isUploadableVital).toList(growable: false),
        metrics,
        effectiveMaxChunkSize,
      );
      final locationChunk = _sameLocationSourceChunk(
        locations,
        effectiveMaxChunkSize,
      );
      final healthChunk = _sameHealthSourceChunk(
        healthItems,
        effectiveMaxChunkSize,
      );
      final deviceStateChunk = _sameSourceAppChunk<DeviceStateRecord>(
        deviceStates,
        effectiveMaxChunkSize,
        sourceAppVersion: (item) => item.sourceAppVersion,
        sourceAppPackageName: (item) => item.sourceAppPackageName,
      );
      final runtimeLogChunk = _sameSourceAppChunk<RuntimeLogRecord>(
        runtimeLogs,
        effectiveMaxChunkSize,
        sourceAppVersion: (item) => item.sourceAppVersion,
        sourceAppPackageName: (item) => item.sourceAppPackageName,
      );
      final hasPrimaryDataRows = locationChunk.isNotEmpty ||
          healthChunk.isNotEmpty ||
          deviceStateChunk.isNotEmpty;
      final suppressRuntimeOnlyUploadNoise =
          !hasPrimaryDataRows && runtimeLogChunk.isNotEmpty;

      final headers = _headers();

      if (locations.isEmpty &&
          healthItems.isEmpty &&
          deviceStates.isEmpty &&
          runtimeLogChunk.isEmpty) {
        return UploadRunResult.skipped(
          emptyVitalIds.isEmpty
              ? 'No pending rows to upload.'
              : 'Only empty health rows were pending; marked as processed.',
        );
      }

      final resolvedIdentity = await _resolveServerDeviceForUpload(
        serverBaseUrl: serverBaseUrl,
        headers: headers,
        prefsState: prefsState,
        deviceRuntime: deviceRuntime,
        persistNetworkLogs: !suppressRuntimeOnlyUploadNoise,
      );
      serverDeviceId = resolvedIdentity.serverSyncState.serverDeviceId;
      if (serverDeviceId.isEmpty) {
        throw StateError('Server registration did not return device.id');
      }
      final deviceKey = await _effectiveDeviceKey(
        settings,
        createIfMissing: false,
      );

      if (locationChunk.isNotEmpty) {
        final chunkKey = _locationChunkKey(locationChunk);
        final sourceAppIdentity = _sourceAppIdentity(locationChunk.first);
        try {
          await _postJson(
            serverBaseUrl: serverBaseUrl,
            path: '/mobile/location/chunks',
            headers: headers,
            body: <String, Object?>{
              'deviceId': serverDeviceId,
              'chunkKey': chunkKey,
              'clientSentAtIso': _nowIso(),
              if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
              ..._sourceAppPayload(sourceAppIdentity),
              'sourceAdapterId': _sourceAdapterId(locationChunk),
              'meta': _locationChunkMeta(locationChunk),
              'points':
                  locationChunk.map(_locationPoint).toList(growable: false),
            },
          );
          await StorageLayer.markLocationsUploaded(
            storageContext,
            locationChunk.map((item) => item.id).toList(growable: false),
          );
          uploadedLocations = locationChunk.length;
          uploadedChunkKeys.add(chunkKey);
          await _recordAcceptedChunk(
            scope: 'location',
            chunkKey: chunkKey,
            pendingCount: max(0, locations.length - locationChunk.length),
            serverBaseUrl: serverBaseUrl,
            headers: headers,
            deviceKey: deviceKey,
            deviceId: serverDeviceId,
          );
        } catch (error, stackTrace) {
          runtimeLog(
            'upload',
            'Location chunk upload failed.',
            tags: const <String>['upload', 'location'],
            context: <String, Object?>{
              'operation': 'upload_chunk',
              'stage': 'post_location_chunk',
              'result': 'error',
              'syncScope': 'location',
              'chunkKey': chunkKey,
              'rowCount': locationChunk.length,
              'pendingCount': max(0, locations.length - locationChunk.length),
              'willRetry': true,
            },
            error: error,
            stackTrace: stackTrace,
          );
          await _markCurrentServerRegistrationStaleIfNeeded(error);
          uploadErrors.add('location: $error');
        }
      }

      if (healthChunk.isNotEmpty) {
        final chunkKey = _healthChunkKey(healthChunk);
        final sourceAppIdentity = _sourceAppIdentity(healthChunk.first);
        try {
          await _postJson(
            serverBaseUrl: serverBaseUrl,
            path: '/mobile/health/chunks',
            headers: headers,
            body: <String, Object?>{
              'deviceId': serverDeviceId,
              'chunkKey': chunkKey,
              'clientSentAtIso': _nowIso(),
              if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
              ..._sourceAppPayload(sourceAppIdentity),
              'sourceAdapterId': _healthSourceAdapterId(healthChunk),
              'samples': healthChunk
                  .map((item) => item.sample)
                  .toList(growable: false),
            },
          );
          await StorageLayer.markVitalsUploaded(
            storageContext,
            healthChunk
                .where((item) => item.vitalId != null)
                .map((item) => item.vitalId!)
                .toList(growable: false),
          );
          await StorageLayer.markMetricsUploaded(
            storageContext,
            healthChunk
                .where((item) => item.metricId != null)
                .map((item) => item.metricId!)
                .toList(growable: false),
          );
          uploadedHealth = healthChunk.length;
          uploadedChunkKeys.add(chunkKey);
          await _recordAcceptedChunk(
            scope: 'health',
            chunkKey: chunkKey,
            pendingCount: max(0, healthItems.length - healthChunk.length),
            serverBaseUrl: serverBaseUrl,
            headers: headers,
            deviceKey: deviceKey,
            deviceId: serverDeviceId,
          );
        } catch (error, stackTrace) {
          runtimeLog(
            'upload',
            'Health chunk upload failed.',
            tags: const <String>['upload', 'health'],
            context: <String, Object?>{
              'operation': 'upload_chunk',
              'stage': 'post_health_chunk',
              'result': 'error',
              'syncScope': 'health',
              'chunkKey': chunkKey,
              'rowCount': healthChunk.length,
              'pendingCount': max(0, healthItems.length - healthChunk.length),
              'willRetry': true,
            },
            error: error,
            stackTrace: stackTrace,
          );
          await _markCurrentServerRegistrationStaleIfNeeded(error);
          uploadErrors.add('health: $error');
        }
      }

      if (deviceStateChunk.isNotEmpty) {
        final serverSyncState = await StorageLayer.loadServerSyncState();
        try {
          for (final state in deviceStateChunk) {
            await _postJson(
              serverBaseUrl: serverBaseUrl,
              path: '/mobile/snapshots',
              headers: headers,
              body: _deviceSnapshotBody(
                deviceId: serverDeviceId,
                deviceKey: deviceKey,
                prefsState: prefsState,
                deviceRuntime: deviceRuntime,
                serverSyncState: serverSyncState,
                state: state,
              ),
            );
          }
          await StorageLayer.markDeviceStatesUploaded(
            storageContext,
            deviceStateChunk.map((item) => item.id).toList(growable: false),
          );
          uploadedDeviceStates = deviceStateChunk.length;
          uploadedChunkKeys.addAll(deviceStateChunk.map((item) => item.id));
          await _recordAcceptedChunk(
            scope: 'device_state',
            chunkKey: deviceStateChunk.last.id,
            pendingCount: max(0, deviceStates.length - deviceStateChunk.length),
            serverBaseUrl: serverBaseUrl,
            headers: headers,
            deviceKey: deviceKey,
            deviceId: serverDeviceId,
          );
        } catch (error, stackTrace) {
          runtimeLog(
            'upload',
            'Device state upload failed.',
            tags: const <String>['upload', 'device_state'],
            context: <String, Object?>{
              'operation': 'upload_chunk',
              'stage': 'post_device_snapshot',
              'result': 'error',
              'syncScope': 'device_state',
              'chunkKey': deviceStateChunk.last.id,
              'rowCount': deviceStateChunk.length,
              'pendingCount': max(0, deviceStates.length - deviceStateChunk.length),
              'willRetry': true,
            },
            error: error,
            stackTrace: stackTrace,
          );
          await _markCurrentServerRegistrationStaleIfNeeded(error);
          uploadErrors.add('device_state: $error');
        }
      }

      if (runtimeLogChunk.isNotEmpty) {
        final chunkKey = _runtimeLogChunkKey(runtimeLogChunk);
        final sourceAppIdentity = _sourceAppIdentity(runtimeLogChunk.first);
        try {
          await _postJson(
            serverBaseUrl: serverBaseUrl,
            path: '/mobile/runtime/log-chunks',
            headers: headers,
            persistNetworkLog: !suppressRuntimeOnlyUploadNoise,
            body: <String, Object?>{
              'deviceId': serverDeviceId,
              'chunkKey': chunkKey,
              'clientSentAtIso': _nowIso(),
              if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
              ..._sourceAppPayload(sourceAppIdentity),
              'events':
                  runtimeLogChunk.map(_runtimeLogEvent).toList(growable: false),
            },
          );
          await RuntimeLogStore.markUploaded(
            runtimeLogChunk.map((item) => item.id).toList(growable: false),
            uploadedAtIso: _nowIso(),
          );
          uploadedRuntimeLogs = runtimeLogChunk.length;
          uploadedChunkKeys.add(chunkKey);
          await _recordAcceptedChunk(
            scope: 'runtime_logs',
            chunkKey: chunkKey,
            pendingCount: max(0, runtimeLogs.length - runtimeLogChunk.length),
            serverBaseUrl: serverBaseUrl,
            headers: headers,
            deviceKey: deviceKey,
            deviceId: serverDeviceId,
            persistNetworkLog: !suppressRuntimeOnlyUploadNoise,
          );
        } catch (error, stackTrace) {
          try {
            await RuntimeLogStore.markRetryable(
              runtimeLogChunk.map((item) => item.id).toList(growable: false),
            );
          } catch (_) {
            // Keep the original upload failure visible.
          }
          runtimeLog(
            'upload',
            'Runtime log chunk upload failed.',
            tags: const <String>['upload', 'runtime_logs'],
            context: <String, Object?>{
              'operation': 'upload_chunk',
              'stage': 'post_runtime_log_chunk',
              'result': 'error',
              'syncScope': 'runtime_logs',
              'chunkKey': chunkKey,
              'rowCount': runtimeLogChunk.length,
              'pendingCount': max(0, runtimeLogs.length - runtimeLogChunk.length),
              'willRetry': true,
            },
            error: error,
            stackTrace: stackTrace,
          );
          await _markCurrentServerRegistrationStaleIfNeeded(error);
          uploadErrors.add('runtime_logs: $error');
        }
      }

      final uploadedAtIso = _nowIso();
      if (uploadErrors.isNotEmpty) {
        await _updateServerSyncState(
          (state) => state.copyWith(
            lastUploadStatus: 'failed',
            lastUploadError: uploadErrors.join(' | '),
            lastUploadAtIso: uploadedAtIso,
          ),
        );
        return UploadRunResult.failed(
          'Upload partially failed: ${uploadErrors.join(' | ')}',
          serverDeviceId: serverDeviceId,
          lastError: uploadErrors.join(' | '),
          locationRows: uploadedLocations,
          healthRows: uploadedHealth,
          deviceStateRows: uploadedDeviceStates,
          runtimeLogRows: uploadedRuntimeLogs,
          lastUploadedChunkKeys: uploadedChunkKeys,
        );
      }

      await _updateServerSyncState(
        (state) => state.copyWith(
          lastUploadStatus: 'ok',
          lastUploadError: '',
          lastUploadAtIso: uploadedAtIso,
          lastSuccessfulUploadAtIso: uploadedAtIso,
        ),
      );

      return UploadRunResult(
        status: 'ok',
        message:
            'Uploaded location=$uploadedLocations health=$uploadedHealth device_state=$uploadedDeviceStates runtime_logs=$uploadedRuntimeLogs rows.',
        locationRows: uploadedLocations,
        healthRows: uploadedHealth,
        deviceStateRows: uploadedDeviceStates,
        runtimeLogRows: uploadedRuntimeLogs,
        serverDeviceId: serverDeviceId,
        bootstrapStatus: resolvedIdentity.serverSyncState.lastBootstrapStatus,
        lastUploadedChunkKeys: uploadedChunkKeys,
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Upload failed.',
        tags: const <String>['upload'],
        context: <String, Object?>{
          'operation': 'upload_pending',
          'stage': 'upload_run',
          'result': 'error',
          'locationRows': uploadedLocations,
          'healthRows': uploadedHealth,
          'deviceStateRows': uploadedDeviceStates,
          'runtimeLogRows': uploadedRuntimeLogs,
          'uploadedChunkKeys': uploadedChunkKeys,
          'willRetry': true,
        },
        error: error,
        stackTrace: stackTrace,
      );
      await _updateServerSyncState(
        (state) => state.copyWith(
          lastUploadStatus: 'failed',
          lastUploadError: '$error',
          lastUploadAtIso: _nowIso(),
        ),
      );
      return UploadRunResult.failed(
        'Upload failed: $error',
        serverDeviceId: serverDeviceId.isEmpty ? null : serverDeviceId,
        lastError: '$error',
        locationRows: uploadedLocations,
        healthRows: uploadedHealth,
        deviceStateRows: uploadedDeviceStates,
        runtimeLogRows: uploadedRuntimeLogs,
        lastUploadedChunkKeys: uploadedChunkKeys,
      );
    }
  }

  static Future<ServerSyncState> checkServerReachability(
    AppSettings settings,
  ) async {
    final serverBaseUrl =
        AppEnvironment.effectiveServerBaseUrl(settings.serverBaseUrl);
    try {
      await _getJson(
        serverBaseUrl: serverBaseUrl,
        path: '/health/ready',
        headers: _headers(),
      );
      return _updateServerSyncState(
        (state) => state.copyWith(
          serverAvailable: true,
          lastReachabilityStatus: 'ok',
          lastReachabilityAtIso: _nowIso(),
        ),
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Server reachability check failed.',
        error: error,
        stackTrace: stackTrace,
      );
      return _updateServerSyncState(
        (state) => state.copyWith(
          serverAvailable: false,
          lastReachabilityStatus: 'unavailable: $error',
          lastReachabilityAtIso: _nowIso(),
        ),
      );
    }
  }

  static Future<_RegistrationBootstrapResult> _resolveServerDeviceForUpload({
    required String serverBaseUrl,
    required Map<String, String> headers,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    bool persistNetworkLogs = true,
  }) async {
    final state = await StorageLayer.loadServerSyncState();
    if (state.serverDeviceId.trim().isNotEmpty) {
      try {
        final bootstrap = await _getJson(
          serverBaseUrl: serverBaseUrl,
          path: '/mobile/devices/${state.serverDeviceId}/bootstrap',
          headers: headers,
          persistNetworkLog: persistNetworkLogs,
        );
        final refreshedState = _applyBootstrapResponse(state, bootstrap);
        await StorageLayer.saveServerSyncState(refreshedState);
        return _RegistrationBootstrapResult(
          serverSyncState: refreshedState,
          bootstrapResponse: bootstrap,
        );
      } catch (error, stackTrace) {
        if (!_isStaleServerRegistrationError(error)) {
          rethrow;
        }
        runtimeLog(
          'upload',
          'Cached server registration is stale; registering again.',
          error: error,
          stackTrace: stackTrace,
        );
        await _markServerRegistrationStale(
          state,
          reason: 'stale server registration: $error',
        );
      }
    }

    return _registerAndBootstrapDevice(
      serverBaseUrl: serverBaseUrl,
      headers: headers,
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      persistNetworkLogs: persistNetworkLogs,
    );
  }

  static Future<_RegistrationBootstrapResult> _registerAndBootstrapDevice({
    required String serverBaseUrl,
    required Map<String, String> headers,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    bool persistNetworkLogs = true,
  }) async {
    final appInstallId = await AppPrefsStore.loadOrCreateAppInstallId();
    final stableDeviceKey =
        await AppPrefsStore.loadOrCreateServerStableDeviceKey();
    final deviceKey = await _effectiveDeviceKey(
      prefsState.settings,
      createIfMissing: true,
    );
    final binding = _activeDevice(deviceRuntime);
    final control = prefsState.controlForm;
    final watchModel = (binding?.watchModel ?? control.watchModel).trim();
    final phoneIdentity = await _loadPhoneIdentity();
    final phoneIdentityPayload = _phoneIdentityPayload(phoneIdentity);
    final registration = await _postJson(
      serverBaseUrl: serverBaseUrl,
      path: '/mobile/devices/register',
      headers: headers,
      persistNetworkLog: persistNetworkLogs,
      body: <String, Object?>{
        'user': <String, Object?>{
          'externalUserKey': 'local:$appInstallId',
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
          ...phoneIdentityPayload,
          if (watchModel.isNotEmpty) 'label': watchModel,
          'capabilities': <String, Object?>{
            'gps': true,
            'healthChunks': true,
            'locationChunks': true,
            'adapter': binding?.adapterId ?? control.sourceType,
          },
          'permissionState': deviceRuntime.permissionGrants,
          if (watchModel.isNotEmpty)
            'meta': <String, Object?>{
              'watchModel': watchModel,
              'adapterId': binding?.adapterId ?? control.sourceType,
            },
        },
        if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
      },
    );

    final device = _objectValue(registration['device']);
    final registeredDeviceId = _textValue(device['id']);
    if (registeredDeviceId.isEmpty) {
      throw StateError('Device registration response is missing device.id');
    }
    final nowIso = _nowIso();
    var nextState = (await StorageLayer.loadServerSyncState()).copyWith(
      serverDeviceId: registeredDeviceId,
      serverStableDeviceKey:
          _textValue(device['stable_device_key'] ?? device['stableDeviceKey']),
      registeredAtIso: nowIso,
      lastBootstrapStatus: 'pending',
      lastUploadError: '',
    );
    await StorageLayer.saveServerSyncState(nextState);

    try {
      final bootstrap = await _getJson(
        serverBaseUrl: serverBaseUrl,
        path: '/mobile/devices/${nextState.serverDeviceId}/bootstrap',
        headers: headers,
        persistNetworkLog: persistNetworkLogs,
      );
      nextState = _applyBootstrapResponse(nextState, bootstrap);
      await StorageLayer.saveServerSyncState(nextState);
      return _RegistrationBootstrapResult(
        serverSyncState: nextState,
        bootstrapResponse: bootstrap,
        didRegister: true,
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Device bootstrap failed after registration.',
        error: error,
        stackTrace: stackTrace,
      );
      nextState = nextState.copyWith(
        lastBootstrapStatus: 'failed: $error',
        lastBootstrapAtIso: _nowIso(),
      );
      await StorageLayer.saveServerSyncState(nextState);
      return _RegistrationBootstrapResult(
        serverSyncState: nextState,
        bootstrapError: error,
        didRegister: true,
      );
    }
  }

  static Future<void> _syncPhoneIdentityToServer({
    required String serverBaseUrl,
    required Map<String, String> headers,
    required String serverDeviceId,
  }) async {
    final payload = _phoneIdentityPayload(await _loadPhoneIdentity());
    if (payload.isEmpty) {
      return;
    }
    try {
      await _patchJson(
        serverBaseUrl: serverBaseUrl,
        path: '/mobile/devices/$serverDeviceId/state',
        headers: headers,
        body: <String, Object?>{
          'device': payload,
        },
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Phone identity update failed.',
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Map<String, Object?> _phoneIdentityPayload(
    PlatformRuntimeSnapshot phoneIdentity,
  ) {
    final payload = <String, Object?>{
      'platform': _firstNotEmpty(<String>[
        phoneIdentity.platform,
        _platformName(),
      ]),
    };
    if (phoneIdentity.vendor.isNotEmpty) {
      payload['vendor'] = phoneIdentity.vendor;
    }
    if (phoneIdentity.model.isNotEmpty) {
      payload['model'] = phoneIdentity.model;
    }
    if (phoneIdentity.osVersion.isNotEmpty) {
      payload['osVersion'] = phoneIdentity.osVersion;
    }
    if (phoneIdentity.appVersion.isNotEmpty) {
      payload['appVersion'] = phoneIdentity.appVersion;
    }
    if (phoneIdentity.packageName.isNotEmpty) {
      payload['packageName'] = phoneIdentity.packageName;
    }
    return payload;
  }

  static Future<Map<String, dynamic>> _postJson({
    required String serverBaseUrl,
    required String path,
    required Map<String, String> headers,
    required Map<String, Object?> body,
    bool persistNetworkLog = true,
  }) async {
    return _sendJson(
      method: 'POST',
      serverBaseUrl: serverBaseUrl,
      path: path,
      headers: headers,
      body: body,
      persistNetworkLog: persistNetworkLog,
    );
  }

  static Future<Map<String, dynamic>> _patchJson({
    required String serverBaseUrl,
    required String path,
    required Map<String, String> headers,
    required Map<String, Object?> body,
    bool persistNetworkLog = true,
  }) async {
    return _sendJson(
      method: 'PATCH',
      serverBaseUrl: serverBaseUrl,
      path: path,
      headers: headers,
      body: body,
      persistNetworkLog: persistNetworkLog,
    );
  }

  static Future<Map<String, dynamic>> _sendJson({
    required String method,
    required String serverBaseUrl,
    required String path,
    required Map<String, String> headers,
    required Map<String, Object?> body,
    bool persistNetworkLog = true,
  }) async {
    final uri = _apiUri(serverBaseUrl, path);
    final sentAt = DateTime.now();
    http.Response? response;
    var networkLogged = false;

    try {
      final encodedBody = jsonEncode(body);
      final request = switch (method) {
        'PATCH' => http.patch(uri, headers: headers, body: encodedBody),
        _ => http.post(uri, headers: headers, body: encodedBody),
      };
      response = await request.timeout(const Duration(seconds: 12));
      final receivedAt = DateTime.now();
      final responseBody = _decodeResponseBodyForLog(response.body);
      AppDebugConsole.network(
        method: method,
        uri: uri,
        requestHeaders: headers,
        requestBody: body,
        statusCode: response.statusCode,
        responseHeaders: response.headers,
        responseBody: responseBody,
        sentAt: sentAt,
        receivedAt: receivedAt,
        persist: persistNetworkLog,
      );
      networkLogged = true;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _HttpStatusException(response.statusCode, response.body);
      }
      return _decodeResponseBody(response.body);
    } catch (error, stackTrace) {
      if (!networkLogged) {
        AppDebugConsole.network(
          method: method,
          uri: uri,
          requestHeaders: headers,
          requestBody: body,
          statusCode: response?.statusCode,
          responseHeaders: response?.headers,
          responseBody: response == null
              ? null
              : _decodeResponseBodyForLog(response.body),
          sentAt: sentAt,
          receivedAt: DateTime.now(),
          error: error,
          persist: persistNetworkLog,
        );
      }
      AppDebugConsole.log(
        'network',
        '$method $path failed.',
        error: error,
        stackTrace: stackTrace,
        persist: persistNetworkLog,
      );
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> _getJson({
    required String serverBaseUrl,
    required String path,
    required Map<String, String> headers,
    bool persistNetworkLog = true,
  }) async {
    final uri = _apiUri(serverBaseUrl, path);
    final sentAt = DateTime.now();
    http.Response? response;
    var networkLogged = false;

    try {
      response = await http
          .get(
            uri,
            headers: headers,
          )
          .timeout(const Duration(seconds: 12));
      final receivedAt = DateTime.now();
      final responseBody = _decodeResponseBodyForLog(response.body);
      AppDebugConsole.network(
        method: 'GET',
        uri: uri,
        requestHeaders: headers,
        statusCode: response.statusCode,
        responseHeaders: response.headers,
        responseBody: responseBody,
        sentAt: sentAt,
        receivedAt: receivedAt,
        persist: persistNetworkLog,
      );
      networkLogged = true;

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw _HttpStatusException(response.statusCode, response.body);
      }
      return _decodeResponseBody(response.body);
    } catch (error, stackTrace) {
      if (!networkLogged) {
        AppDebugConsole.network(
          method: 'GET',
          uri: uri,
          requestHeaders: headers,
          statusCode: response?.statusCode,
          responseHeaders: response?.headers,
          responseBody: response == null
              ? null
              : _decodeResponseBodyForLog(response.body),
          sentAt: sentAt,
          receivedAt: DateTime.now(),
          error: error,
          persist: persistNetworkLog,
        );
      }
      AppDebugConsole.log(
        'network',
        'GET $path failed.',
        error: error,
        stackTrace: stackTrace,
        persist: persistNetworkLog,
      );
      rethrow;
    }
  }

  static Map<String, dynamic> _decodeResponseBody(String raw) {
    if (raw.trim().isEmpty) {
      return <String, dynamic>{};
    }
    final decoded = jsonDecode(raw);
    if (decoded is Map) {
      return decoded.cast<String, dynamic>();
    }
    return <String, dynamic>{'value': decoded};
  }

  static Object? _decodeResponseBodyForLog(String raw) {
    if (raw.trim().isEmpty) {
      return <String, dynamic>{};
    }
    try {
      return jsonDecode(raw);
    } catch (_) {
      return raw;
    }
  }

  static Uri _apiUri(String serverBaseUrl, String path) {
    final cleanBase = serverBaseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    final apiBase = cleanBase.endsWith('/api') ? cleanBase : '$cleanBase/api';
    return Uri.parse('$apiBase$path');
  }

  static Map<String, String> _headers() {
    return <String, String>{
      'Content-Type': 'application/json',
    };
  }

  static Future<String> _effectiveDeviceKey(
    AppSettings _, {
    required bool createIfMissing,
  }) async {
    return createIfMissing
        ? AppPrefsStore.loadOrCreateServerDeviceUploadKey()
        : AppPrefsStore.loadServerDeviceUploadKey();
  }

  static Future<void> _recordAcceptedChunk({
    required String scope,
    required String chunkKey,
    required int pendingCount,
    required String serverBaseUrl,
    required Map<String, String> headers,
    required String deviceKey,
    required String deviceId,
    bool persistNetworkLog = true,
  }) async {
    final acceptedAtIso = _nowIso();
    await _updateServerSyncState((state) {
      return switch (scope) {
        'location' => state.copyWith(
            lastAcceptedLocationChunkKey: chunkKey,
            lastUploadStatus: 'accepted_location',
            lastUploadAtIso: acceptedAtIso,
            lastSuccessfulUploadAtIso: acceptedAtIso,
          ),
        'health' => state.copyWith(
            lastAcceptedHealthChunkKey: chunkKey,
            lastUploadStatus: 'accepted_health',
            lastUploadAtIso: acceptedAtIso,
            lastSuccessfulUploadAtIso: acceptedAtIso,
          ),
        'device_state' => state.copyWith(
            lastAcceptedDeviceStateKey: chunkKey,
            lastUploadStatus: 'accepted_device_state',
            lastUploadAtIso: acceptedAtIso,
            lastSuccessfulUploadAtIso: acceptedAtIso,
          ),
        'runtime_logs' => state.copyWith(
            lastAcceptedRuntimeLogChunkKey: chunkKey,
            lastUploadStatus: 'accepted_runtime_logs',
            lastUploadAtIso: acceptedAtIso,
            lastSuccessfulUploadAtIso: acceptedAtIso,
          ),
        _ => state.copyWith(
            lastUploadStatus: 'accepted',
            lastUploadAtIso: acceptedAtIso,
            lastSuccessfulUploadAtIso: acceptedAtIso,
          ),
      };
    });

    try {
      await _postJson(
        serverBaseUrl: serverBaseUrl,
        path: '/mobile/sync/ack',
        headers: headers,
        persistNetworkLog: persistNetworkLog,
        body: <String, Object?>{
          'deviceId': deviceId,
          'syncScope': scope,
          'cursorValue': chunkKey,
          'pendingCount': pendingCount,
          if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
        },
      );
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Sync ack failed for $scope/$chunkKey.',
        tags: const <String>['upload', 'sync_ack'],
        context: <String, Object?>{
          'operation': 'sync_ack',
          'stage': 'post_sync_ack',
          'result': 'error',
          'syncScope': scope,
          'chunkKey': chunkKey,
          'pendingCount': pendingCount,
          'willRetry': false,
        },
        error: error,
        stackTrace: stackTrace,
      );
    }
  }

  static Future<ServerSyncState> _updateServerSyncState(
    ServerSyncState Function(ServerSyncState state) mutate,
  ) async {
    final current = await StorageLayer.loadServerSyncState();
    final next = mutate(current);
    await StorageLayer.saveServerSyncState(next);
    return next;
  }

  static Future<void> _markServerRegistrationStale(
    ServerSyncState state, {
    required String reason,
  }) async {
    await StorageLayer.saveServerSyncState(
      state.copyWith(
        serverDeviceId: '',
        registeredAtIso: '',
        lastBootstrapStatus: 'stale_registration',
        lastBootstrapAtIso: _nowIso(),
        lastUploadStatus: 'needs_registration',
        lastUploadError: reason,
        lastUploadAtIso: _nowIso(),
      ),
    );
  }

  static Future<void> _markCurrentServerRegistrationStaleIfNeeded(
    Object error,
  ) async {
    if (!_isStaleServerRegistrationError(error)) {
      return;
    }
    final state = await StorageLayer.loadServerSyncState();
    if (state.serverDeviceId.trim().isEmpty) {
      return;
    }
    await _markServerRegistrationStale(
      state,
      reason: 'server rejected cached registration: $error',
    );
  }

  static bool _isStaleServerRegistrationError(Object error) {
    return error is _HttpStatusException &&
        (error.statusCode == 401 ||
            error.statusCode == 404 ||
            error.statusCode == 410);
  }

  static ServerSyncState _applyBootstrapResponse(
    ServerSyncState base,
    Map<String, dynamic> response,
  ) {
    final latest = _objectValue(response['latest']);
    final device = _objectValue(response['device']);
    final location = _objectValue(
      latest['locationChunk'] ?? latest['location_chunk'],
    );
    final health = _objectValue(
      latest['healthChunk'] ?? latest['health_chunk'],
    );
    final deviceState = _objectValue(
      latest['snapshot'] ?? latest['deviceState'] ?? latest['device_state'],
    );
    final runtimeLogs = _objectValue(
      latest['runtimeLogChunk'] ?? latest['runtime_log_chunk'],
    );

    return base.copyWith(
      serverDeviceId: _firstNotEmpty(<String>[
        _textValue(device['id']),
        base.serverDeviceId,
      ]),
      serverStableDeviceKey: _firstNotEmpty(<String>[
        _textValue(device['stable_device_key'] ?? device['stableDeviceKey']),
        base.serverStableDeviceKey,
      ]),
      lastBootstrapStatus: 'ok',
      lastBootstrapAtIso: _nowIso(),
      lastAcceptedLocationChunkKey: _firstNotEmpty(<String>[
        _textValue(location['chunk_key'] ?? location['chunkKey']),
        _cursorValue(response, 'location'),
        base.lastAcceptedLocationChunkKey,
      ]),
      lastAcceptedHealthChunkKey: _firstNotEmpty(<String>[
        _textValue(health['chunk_key'] ?? health['chunkKey']),
        _cursorValue(response, 'health'),
        base.lastAcceptedHealthChunkKey,
      ]),
      lastAcceptedDeviceStateKey: _firstNotEmpty(<String>[
        _textValue(deviceState['snapshot_key'] ?? deviceState['snapshotKey']),
        _cursorValue(response, 'device_state'),
        base.lastAcceptedDeviceStateKey,
      ]),
      lastAcceptedRuntimeLogChunkKey: _firstNotEmpty(<String>[
        _textValue(runtimeLogs['chunk_key'] ?? runtimeLogs['chunkKey']),
        _cursorValue(response, 'runtime_logs'),
        base.lastAcceptedRuntimeLogChunkKey,
      ]),
    );
  }

  static String _cursorValue(Map<String, dynamic> response, String scope) {
    final rawCursors = response['cursors'];
    if (rawCursors is List) {
      for (final item in rawCursors) {
        final cursor = _objectValue(item);
        if (_textValue(cursor['sync_scope'] ?? cursor['syncScope']) == scope) {
          return _textValue(cursor['cursor_value'] ?? cursor['cursorValue']);
        }
      }
    }
    if (rawCursors is Map) {
      final cursor = _objectValue(rawCursors[scope]);
      return _textValue(cursor['cursor_value'] ?? cursor['cursorValue']);
    }
    return '';
  }

  static String _locationChunkKey(List<DeviceLocationRecord> chunk) {
    if (chunk.isEmpty) {
      return 'loc:empty';
    }
    return 'loc:${chunk.first.id}:${chunk.last.id}:${chunk.length}';
  }

  static String _healthChunkKey(List<_HealthPendingItem> chunk) {
    if (chunk.isEmpty) {
      return 'health:empty';
    }
    return 'health:${chunk.first.localKey}:${chunk.last.localKey}:'
        '${chunk.length}';
  }

  static String _runtimeLogChunkKey(List<RuntimeLogRecord> chunk) {
    if (chunk.isEmpty) {
      return 'runtime:empty';
    }
    return 'runtime:${chunk.first.id}:${chunk.last.id}:${chunk.length}';
  }

  static Map<String, Object?> _runtimeLogEvent(RuntimeLogRecord record) {
    return <String, Object?>{
      'eventId': record.id,
      'localRecordId': _runtimeLogLocalRecordId(record),
      't': record.recordedAtIso,
      'createdAtIso': record.createdAtIso,
      'level': record.level,
      'scope': record.scope,
      'message': record.message,
      'tags': record.tags,
      'context': record.context,
    };
  }

  static String _runtimeLogLocalRecordId(RuntimeLogRecord record) {
    final value = record.context['localRecordId'] ??
        record.context['local_record_id'] ??
        record.context['recordId'] ??
        record.context['record_id'];
    final text = value?.toString().trim();
    return text == null || text.isEmpty ? record.id : text;
  }

  static List<T> _sameSourceAppChunk<T>(
    List<T> records,
    int limit, {
    required String Function(T item) sourceAppVersion,
    required String Function(T item) sourceAppPackageName,
  }) {
    if (records.isEmpty) {
      return <T>[];
    }
    final firstVersion = sourceAppVersion(records.first).trim();
    final firstPackageName = sourceAppPackageName(records.first).trim();
    final result = <T>[];
    for (final record in records) {
      if (result.length >= limit) {
        break;
      }
      if (sourceAppVersion(record).trim() != firstVersion ||
          sourceAppPackageName(record).trim() != firstPackageName) {
        break;
      }
      result.add(record);
    }
    return result;
  }

  static List<T> _sameSourceAdapterChunk<T>(
    List<T> records,
    int limit, {
    required String Function(T item) sourceAppVersion,
    required String Function(T item) sourceAppPackageName,
    required String Function(T item) sourceAdapterId,
  }) {
    if (records.isEmpty) {
      return <T>[];
    }
    final firstVersion = sourceAppVersion(records.first).trim();
    final firstPackageName = sourceAppPackageName(records.first).trim();
    final firstAdapterId = sourceAdapterId(records.first).trim();
    final result = <T>[];
    for (final record in records) {
      if (result.length >= limit) {
        break;
      }
      if (sourceAppVersion(record).trim() != firstVersion ||
          sourceAppPackageName(record).trim() != firstPackageName ||
          sourceAdapterId(record).trim() != firstAdapterId) {
        break;
      }
      result.add(record);
    }
    return result;
  }

  static List<DeviceLocationRecord> _sameLocationSourceChunk(
    List<DeviceLocationRecord> records,
    int limit,
  ) {
    return _sameSourceAdapterChunk(
      records,
      limit,
      sourceAppVersion: (item) => item.sourceAppVersion,
      sourceAppPackageName: (item) => item.sourceAppPackageName,
      sourceAdapterId: _locationRecordSourceAdapterId,
    );
  }

  static List<_HealthPendingItem> _sameHealthSourceChunk(
    List<_HealthPendingItem> records,
    int limit,
  ) {
    return _sameSourceAdapterChunk(
      records,
      limit,
      sourceAppVersion: (item) => item.sourceAppVersion,
      sourceAppPackageName: (item) => item.sourceAppPackageName,
      sourceAdapterId: (item) => item.sourceAdapterId,
    );
  }

  static List<T> sameSourceAppChunkForTesting<T>(
    List<T> records,
    int limit, {
    required String Function(T item) sourceAppVersion,
    required String Function(T item) sourceAppPackageName,
  }) {
    return _sameSourceAppChunk(
      records,
      limit,
      sourceAppVersion: sourceAppVersion,
      sourceAppPackageName: sourceAppPackageName,
    );
  }

  static List<Map<String, Object?>> healthSamplesForTesting(
    List<DeviceVitalRecord> vitals,
    List<DeviceMetricRecord> metrics,
    int limit,
  ) {
    return _buildHealthItems(vitals, metrics, limit)
        .map((item) => item.sample)
        .toList(growable: false);
  }

  static List<Map<String, Object?>> healthChunkSamplesForTesting(
    List<DeviceVitalRecord> vitals,
    List<DeviceMetricRecord> metrics,
    int limit,
  ) {
    return _sameHealthSourceChunk(
      _buildHealthItems(vitals, metrics, limit),
      limit,
    ).map((item) => item.sample).toList(growable: false);
  }

  static _ChunkSourceAppIdentity _sourceAppIdentity(Object item) {
    if (item is DeviceLocationRecord) {
      return _ChunkSourceAppIdentity(
        appVersion: item.sourceAppVersion,
        packageName: item.sourceAppPackageName,
      );
    }
    if (item is DeviceStateRecord) {
      return _ChunkSourceAppIdentity(
        appVersion: item.sourceAppVersion,
        packageName: item.sourceAppPackageName,
      );
    }
    if (item is RuntimeLogRecord) {
      return _ChunkSourceAppIdentity(
        appVersion: item.sourceAppVersion,
        packageName: item.sourceAppPackageName,
      );
    }
    if (item is _HealthPendingItem) {
      return _ChunkSourceAppIdentity(
        appVersion: item.sourceAppVersion,
        packageName: item.sourceAppPackageName,
      );
    }
    return _ChunkSourceAppIdentity(appVersion: '', packageName: '');
  }

  static Map<String, Object?> _sourceAppPayload(
    _ChunkSourceAppIdentity identity,
  ) {
    return <String, Object?>{
      if (identity.appVersion.isNotEmpty)
        'sourceAppVersion': identity.appVersion,
      if (identity.packageName.isNotEmpty)
        'sourcePackageName': identity.packageName,
    };
  }

  static Map<String, dynamic> _objectValue(Object? value) {
    if (value is Map) {
      return value.cast<String, dynamic>();
    }
    return <String, dynamic>{};
  }

  static String _textValue(Object? value) {
    if (value == null) {
      return '';
    }
    return value.toString().trim();
  }

  static String _firstNotEmpty(List<String> values) {
    for (final value in values) {
      if (value.trim().isNotEmpty) {
        return value.trim();
      }
    }
    return '';
  }

  static String _nowIso() => DateTime.now().toUtc().toIso8601String();

  static int _bounded(int value, {required int minValue}) {
    return value < minValue ? minValue : value;
  }

  static String _platformName() {
    if (kIsWeb) {
      return 'web';
    }
    return defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';
  }

  static Future<PlatformRuntimeSnapshot> _loadPhoneIdentity() async {
    if (kIsWeb) {
      return PlatformRuntimeSnapshot.fallback(platform: 'web');
    }
    try {
      return const PlatformBridgeService().inspectRuntime();
    } catch (error, stackTrace) {
      runtimeLog(
        'upload',
        'Failed to inspect phone identity.',
        error: error,
        stackTrace: stackTrace,
      );
      return PlatformRuntimeSnapshot.fallback(platform: _platformName());
    }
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
      return 'phone_gps';
    }
    final first = _locationRecordSourceAdapterId(records.first);
    if (first.isEmpty) {
      return 'phone_gps';
    }
    final allSame =
        records.every((item) => _locationRecordSourceAdapterId(item) == first);
    return allSame ? first : 'mixed_location';
  }

  static Map<String, Object?> _locationChunkMeta(
    List<DeviceLocationRecord> records,
  ) {
    final sourceAdapterIds = _distinctSorted(
      records.map(_locationRecordSourceAdapterId),
    );
    final localDeviceIds = _distinctSorted(
      records.map((item) => item.deviceId),
    );
    final linkedDeviceIds = _distinctSorted(
      records
          .map((item) => item.deviceId)
          .where((item) => item.trim().isNotEmpty && item != 'phone-only'),
    );
    return <String, Object?>{
      if (sourceAdapterIds.isNotEmpty) 'sourceAdapterIds': sourceAdapterIds,
      if (localDeviceIds.isNotEmpty) 'localDeviceIds': localDeviceIds,
      if (linkedDeviceIds.isNotEmpty) 'linkedDeviceIds': linkedDeviceIds,
    };
  }

  static List<String> _distinctSorted(Iterable<String> values) {
    final result = <String>{
      for (final value in values)
        if (value.trim().isNotEmpty) value.trim(),
    }.toList(growable: false);
    result.sort();
    return result;
  }

  static Map<String, Object?> _locationPoint(DeviceLocationRecord record) {
    final sourceAdapterId = _locationRecordSourceAdapterId(record);
    final legacySourceAdapterId = record.sourceAdapterId.trim();
    return <String, Object?>{
      't': record.measuredAtIso,
      'receivedAtIso': record.receivedAtIso,
      'lat': record.latitude,
      'lon': record.longitude,
      'acc': record.accuracyM,
      'p': record.provider,
      'sourceAdapterId': sourceAdapterId,
      if (legacySourceAdapterId.isNotEmpty &&
          legacySourceAdapterId != sourceAdapterId)
        'legacySourceAdapterId': legacySourceAdapterId,
      'localDeviceId': record.deviceId,
      if (record.deviceId.trim().isNotEmpty && record.deviceId != 'phone-only')
        'linkedDeviceId': record.deviceId,
    };
  }

  static String _locationRecordSourceAdapterId(DeviceLocationRecord record) {
    return 'phone_gps';
  }

  static Map<String, Object?> _deviceSnapshotBody({
    required String deviceId,
    required String deviceKey,
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required ServerSyncState serverSyncState,
    required DeviceStateRecord state,
  }) {
    final settings = prefsState.settings;
    return <String, Object?>{
      'deviceId': deviceId,
      if (deviceKey.isNotEmpty) 'deviceKey': deviceKey,
      'snapshotKey': state.id,
      'recordedAt': state.recordedAtIso,
      'clientSentAtIso': _nowIso(),
      ..._sourceAppPayload(_sourceAppIdentity(state)),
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
      'healthConnectState': <String, Object?>{
        'selectedAdapterId': deviceRuntime.selectedAdapterId,
      },
      'locationState': <String, Object?>{
        'gpsEnabled': settings.gpsEnabled,
        'gpsIntervalSeconds': settings.gpsIntervalSeconds,
        'gpsAccuracyTargetM': settings.gpsAccuracyTargetM,
        'gpsRetryPoorAccuracySeconds': settings.gpsRetryPoorAccuracySeconds,
        'gpsMinDistanceM': settings.gpsMinDistanceM,
      },
      'appState': <String, Object?>{
        'latestSyncSeconds': settings.latestSyncSeconds,
        'healthConnectEnabled': settings.healthConnectEnabled,
        'bleEnabled': settings.bleEnabled,
        'uploadEnabled': settings.uploadEnabled,
        'uploadIntervalSeconds': settings.uploadIntervalSeconds,
        'uploadMaxChunkSize': settings.uploadMaxChunkSize,
        'serverPolicyRevision': serverSyncState.lastPolicyRevision,
        'serverPolicyStatus': serverSyncState.lastPolicyStatus,
        'serverPolicyFetchAtIso': serverSyncState.lastPolicyFetchAtIso,
        'serverPolicyAppliedAtIso': serverSyncState.lastPolicyAppliedAtIso,
        'lastServerNoticeId': serverSyncState.lastServerNoticeId,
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
          localKey: 'vital:${item.id}',
          measuredAtIso: item.measuredAtIso,
          sourceAdapterId: item.sourceAdapterId,
          sourceAppVersion: item.sourceAppVersion,
          sourceAppPackageName: item.sourceAppPackageName,
          vitalId: item.id,
          metricId: null,
          sample: <String, Object?>{
            't': item.measuredAtIso,
            'receivedAtIso': item.receivedAtIso,
            if (item.pulse > 0) 'hr': item.pulse,
            if (item.spo2 > 0) 'spo2': item.spo2,
            if (item.batteryPct > 0) 'battery': item.batteryPct,
            'sourceAdapterId': item.sourceAdapterId,
            if (item.sourceLabel.isNotEmpty) 'source': item.sourceLabel,
            if (item.sourcePackageName.isNotEmpty)
              'pkg': item.sourcePackageName,
          },
        ),
      ),
      ...metrics.where(_isUploadableMetric).map(
            (item) => _HealthPendingItem(
              localKey: 'metric:${item.id}',
              measuredAtIso: item.measuredAtIso,
              sourceAdapterId: item.sourceAdapterId,
              sourceAppVersion: item.sourceAppVersion,
              sourceAppPackageName: item.sourceAppPackageName,
              vitalId: null,
              metricId: item.id,
              sample: <String, Object?>{
                't': item.measuredAtIso,
                'receivedAtIso': item.receivedAtIso,
                'steps': item.valueInt ?? item.valueDouble?.round(),
                'sourceAdapterId': item.sourceAdapterId,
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

  static bool _isUploadableVital(DeviceVitalRecord record) {
    return record.pulse > 0 || record.spo2 > 0 || record.batteryPct > 0;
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

class _RegistrationBootstrapResult {
  const _RegistrationBootstrapResult({
    required this.serverSyncState,
    this.bootstrapResponse,
    this.bootstrapError,
    this.didRegister = false,
  });

  final ServerSyncState serverSyncState;
  final Map<String, dynamic>? bootstrapResponse;
  final Object? bootstrapError;
  final bool didRegister;
}

class _HttpStatusException implements Exception {
  const _HttpStatusException(this.statusCode, this.body);

  final int statusCode;
  final String body;

  @override
  String toString() => 'HTTP $statusCode: $body';
}

class _HealthPendingItem {
  const _HealthPendingItem({
    required this.localKey,
    required this.measuredAtIso,
    required this.sourceAdapterId,
    required this.sourceAppVersion,
    required this.sourceAppPackageName,
    required this.vitalId,
    required this.metricId,
    required this.sample,
  });

  final String localKey;
  final String measuredAtIso;
  final String sourceAdapterId;
  final String sourceAppVersion;
  final String sourceAppPackageName;
  final String? vitalId;
  final String? metricId;
  final Map<String, Object?> sample;
}

class _ChunkSourceAppIdentity {
  _ChunkSourceAppIdentity({
    required String appVersion,
    required String packageName,
  })  : appVersion = appVersion.trim(),
        packageName = packageName.trim();

  final String appVersion;
  final String packageName;
}
