import 'dart:developer' as developer;

import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/server_sync_state.dart';
import '../models/ward.dart';
import '../services/local_cache_service.dart';
import '../services/local_database_backend.dart';
import '../services/source_app_identity_service.dart';

void _bootLog(String message) {
  developer.log(message, name: 'WatchGuardBoot');
  // ignore: avoid_print
  print('WG_BOOT $message');
}

class StorageLayerContext {
  const StorageLayerContext({
    required this.localDatabase,
  });

  final LocalDatabaseBackend localDatabase;
}

class StorageUiStateSnapshot {
  const StorageUiStateSnapshot({
    required this.prefsState,
    required this.deviceRuntime,
    required this.uiSummary,
    required this.serverSyncState,
  });

  final AppPrefsState prefsState;
  final DeviceRuntimeState deviceRuntime;
  final UiSummaryState uiSummary;
  final ServerSyncState serverSyncState;
}

class StorageLocalStateSnapshot {
  const StorageLocalStateSnapshot({
    required this.summary,
    required this.recentVitalRecords,
    required this.recentMetricRecords,
    required this.recentLocationRecords,
    required this.recentDeviceStateRecords,
  });

  final LocalDatabaseSummary summary;
  final List<DeviceVitalRecord> recentVitalRecords;
  final List<DeviceMetricRecord> recentMetricRecords;
  final List<DeviceLocationRecord> recentLocationRecords;
  final List<DeviceStateRecord> recentDeviceStateRecords;
}

class StorageBootstrapSnapshot {
  const StorageBootstrapSnapshot({
    required this.context,
    required this.uiState,
    required this.localState,
  });

  final StorageLayerContext context;
  final StorageUiStateSnapshot uiState;
  final StorageLocalStateSnapshot localState;
}

class StorageLayer {
  StorageLayer._();

  static Future<StorageLayerContext> createContext() async {
    final localDatabase = await createLocalDatabaseBackend();
    return StorageLayerContext(localDatabase: localDatabase);
  }

  static Future<StorageBootstrapSnapshot> bootstrap({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    _bootLog('storage.bootstrap: createContext start');
    final context = await createContext();
    _bootLog('storage.bootstrap: createContext complete');
    _bootLog('storage.bootstrap: loadUiState start');
    final uiState = await loadUiState();
    _bootLog('storage.bootstrap: loadUiState complete');
    _bootLog('storage.bootstrap: loadLocalState start');
    final localState = await loadLocalState(
      context,
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
    _bootLog('storage.bootstrap: loadLocalState complete');
    return StorageBootstrapSnapshot(
      context: context,
      uiState: uiState,
      localState: localState,
    );
  }

  static Future<StorageUiStateSnapshot> loadUiState() =>
      _StoragePrefsStore.loadUiState();

  static Future<AppPrefsState> loadPrefsState() =>
      AppPrefsStore.loadPrefsState();

  static Future<DeviceRuntimeState> loadDeviceRuntime() =>
      AppPrefsStore.loadDeviceRuntime();

  static Future<UiSummaryState> loadUiSummary() =>
      AppPrefsStore.loadUiSummary();

  static Future<ServerSyncState> loadServerSyncState() =>
      AppPrefsStore.loadServerSyncState();

  static Future<void> saveServerSyncState(ServerSyncState state) =>
      AppPrefsStore.saveServerSyncState(state);

  static Future<void> persistUiState({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required UiSummaryState uiSummary,
  }) {
    return _StoragePrefsStore.persistUiState(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      uiSummary: uiSummary,
    );
  }

  static Future<void> savePrefsState(AppPrefsState state) =>
      AppPrefsStore.savePrefsState(state);

  static Future<void> saveDeviceRuntime(DeviceRuntimeState state) =>
      AppPrefsStore.saveDeviceRuntime(state);

  static Future<void> saveUiSummary(UiSummaryState state) =>
      AppPrefsStore.saveUiSummary(state);

  static Future<bool> hasShownPermissionCenter() =>
      AppPrefsStore.hasShownPermissionCenter();

  static Future<void> markPermissionCenterShown() =>
      AppPrefsStore.markPermissionCenterShown();

  static Future<StorageLocalStateSnapshot> loadLocalState(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return _StorageDatabaseStore(context).loadLocalState(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  static Future<LocalDatabaseSummary> loadSummary(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
  }) {
    return context.localDatabase.loadSummary(
      wardId: wardId,
      deviceId: deviceId,
    );
  }

  static Future<List<DeviceVitalRecord>> loadRecentVitals(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return context.localDatabase.loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  static Future<List<DeviceMetricRecord>> loadRecentMetrics(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return context.localDatabase.loadRecentMetrics(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  static Future<List<DeviceLocationRecord>> loadRecentLocations(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return context.localDatabase.loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  static Future<List<DeviceStateRecord>> loadRecentDeviceStates(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) {
    return context.localDatabase.loadRecentDeviceStates(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
  }

  static Future<List<RuntimeLogRecord>> loadRecentRuntimeLogs(
    StorageLayerContext context, {
    int limit = 100,
  }) {
    return context.localDatabase.loadRecentRuntimeLogs(limit: limit);
  }

  static Future<List<DeviceVitalRecord>> loadPendingVitals(
    StorageLayerContext context, {
    int limit = 30,
  }) {
    return context.localDatabase.loadPendingVitals(limit: limit);
  }

  static Future<List<DeviceMetricRecord>> loadPendingMetrics(
    StorageLayerContext context, {
    int limit = 30,
  }) {
    return context.localDatabase.loadPendingMetrics(limit: limit);
  }

  static Future<List<DeviceLocationRecord>> loadPendingLocations(
    StorageLayerContext context, {
    int limit = 30,
  }) {
    return context.localDatabase.loadPendingLocations(limit: limit);
  }

  static Future<List<DeviceStateRecord>> loadPendingDeviceStates(
    StorageLayerContext context, {
    int limit = 30,
  }) {
    return context.localDatabase.loadPendingDeviceStates(limit: limit);
  }

  static Future<List<RuntimeLogRecord>> loadPendingRuntimeLogs(
    StorageLayerContext context, {
    int limit = 30,
  }) {
    return context.localDatabase.loadPendingRuntimeLogs(limit: limit);
  }

  static Future<void> markVitalsUploaded(
    StorageLayerContext context,
    List<String> ids,
  ) {
    return context.localDatabase.markVitalsUploaded(ids);
  }

  static Future<void> markMetricsUploaded(
    StorageLayerContext context,
    List<String> ids,
  ) {
    return context.localDatabase.markMetricsUploaded(ids);
  }

  static Future<void> markLocationsUploaded(
    StorageLayerContext context,
    List<String> ids,
  ) {
    return context.localDatabase.markLocationsUploaded(ids);
  }

  static Future<void> markDeviceStatesUploaded(
    StorageLayerContext context,
    List<String> ids,
  ) {
    return context.localDatabase.markDeviceStatesUploaded(ids);
  }

  static Future<void> markRuntimeLogsUploaded(
    StorageLayerContext context,
    List<String> ids, {
    required String uploadedAtIso,
  }) {
    return context.localDatabase.markRuntimeLogsUploaded(
      ids,
      uploadedAtIso: uploadedAtIso,
    );
  }

  static Future<void> markRuntimeLogsRetryable(
    StorageLayerContext context,
    List<String> ids,
  ) {
    return context.localDatabase.markRuntimeLogsRetryable(ids);
  }

  static Future<void> clearRuntimeLogs(StorageLayerContext context) {
    return context.localDatabase.clearRuntimeLogs();
  }

  static Future<bool> insertVital(
    StorageLayerContext context,
    DeviceVitalRecord record,
  ) async {
    return context.localDatabase.insertVital(
      await _withSourceAppIdentity(record),
    );
  }

  static Future<bool> insertMetric(
    StorageLayerContext context,
    DeviceMetricRecord record,
  ) async {
    return context.localDatabase.insertMetric(
      await _withSourceAppIdentity(record),
    );
  }

  static Future<bool> insertLocation(
    StorageLayerContext context,
    DeviceLocationRecord record,
  ) async {
    return context.localDatabase.insertLocation(
      await _withSourceAppIdentity(record),
    );
  }

  static Future<bool> insertDeviceState(
    StorageLayerContext context,
    DeviceStateRecord record,
  ) async {
    return context.localDatabase.insertDeviceState(
      await _withSourceAppIdentity(record),
    );
  }

  static Future<bool> insertRuntimeLog(
    StorageLayerContext context,
    RuntimeLogRecord record,
  ) async {
    return context.localDatabase.insertRuntimeLog(
      await _withSourceAppIdentity(record),
    );
  }

  static Future<void> clearAll(
    StorageLayerContext context, {
    String? wardId,
    String? deviceId,
  }) {
    return context.localDatabase.clearAll(
      wardId: wardId,
      deviceId: deviceId,
    );
  }

  static Future<void> dispose(StorageLayerContext context) =>
      context.localDatabase.dispose();

  static Future<T> _withSourceAppIdentity<T>(T record) async {
    final identity = await SourceAppIdentityService.current();
    if (identity.appVersion.isEmpty && identity.packageName.isEmpty) {
      return record;
    }
    if (record is DeviceVitalRecord) {
      return record.copyWith(
        sourceAppVersion: record.sourceAppVersion.trim().isEmpty
            ? identity.appVersion
            : record.sourceAppVersion,
        sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
            ? identity.packageName
            : record.sourceAppPackageName,
      ) as T;
    }
    if (record is DeviceMetricRecord) {
      return record.copyWith(
        sourceAppVersion: record.sourceAppVersion.trim().isEmpty
            ? identity.appVersion
            : record.sourceAppVersion,
        sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
            ? identity.packageName
            : record.sourceAppPackageName,
      ) as T;
    }
    if (record is DeviceLocationRecord) {
      return record.copyWith(
        sourceAppVersion: record.sourceAppVersion.trim().isEmpty
            ? identity.appVersion
            : record.sourceAppVersion,
        sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
            ? identity.packageName
            : record.sourceAppPackageName,
      ) as T;
    }
    if (record is DeviceStateRecord) {
      return record.copyWith(
        sourceAppVersion: record.sourceAppVersion.trim().isEmpty
            ? identity.appVersion
            : record.sourceAppVersion,
        sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
            ? identity.packageName
            : record.sourceAppPackageName,
      ) as T;
    }
    if (record is RuntimeLogRecord) {
      return record.copyWith(
        sourceAppVersion: record.sourceAppVersion.trim().isEmpty
            ? identity.appVersion
            : record.sourceAppVersion,
        sourceAppPackageName: record.sourceAppPackageName.trim().isEmpty
            ? identity.packageName
            : record.sourceAppPackageName,
      ) as T;
    }
    return record;
  }
}

class _StoragePrefsStore {
  _StoragePrefsStore._();

  static Future<StorageUiStateSnapshot> loadUiState() async {
    final prefsState = await AppPrefsStore.loadPrefsState();
    final deviceRuntime = await AppPrefsStore.loadDeviceRuntime();
    final uiSummary = await AppPrefsStore.loadUiSummary();
    final serverSyncState = await AppPrefsStore.loadServerSyncState();
    return StorageUiStateSnapshot(
      prefsState: prefsState,
      deviceRuntime: deviceRuntime,
      uiSummary: uiSummary,
      serverSyncState: serverSyncState,
    );
  }

  static Future<void> persistUiState({
    required AppPrefsState prefsState,
    required DeviceRuntimeState deviceRuntime,
    required UiSummaryState uiSummary,
  }) async {
    await Future.wait(<Future<void>>[
      AppPrefsStore.savePrefsState(prefsState),
      AppPrefsStore.saveDeviceRuntime(deviceRuntime),
      AppPrefsStore.saveUiSummary(uiSummary),
    ]);
  }
}

class _StorageDatabaseStore {
  const _StorageDatabaseStore(this.context);

  final StorageLayerContext context;

  Future<StorageLocalStateSnapshot> loadLocalState({
    String? wardId,
    String? deviceId,
    int limit = 24,
  }) async {
    final summary = await context.localDatabase.loadSummary(
      wardId: wardId,
      deviceId: deviceId,
    );
    final recentVitalRecords = await context.localDatabase.loadRecentVitals(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
    final recentMetricRecords = await context.localDatabase.loadRecentMetrics(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
    final recentLocationRecords =
        await context.localDatabase.loadRecentLocations(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
    final recentDeviceStateRecords =
        await context.localDatabase.loadRecentDeviceStates(
      wardId: wardId,
      deviceId: deviceId,
      limit: limit,
    );
    return StorageLocalStateSnapshot(
      summary: summary,
      recentVitalRecords: recentVitalRecords,
      recentMetricRecords: recentMetricRecords,
      recentLocationRecords: recentLocationRecords,
      recentDeviceStateRecords: recentDeviceStateRecords,
    );
  }
}
