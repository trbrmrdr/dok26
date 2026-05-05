import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/ward.dart';
import '../services/gps_policy_service.dart';
import '../services/local_cache_service.dart';
import '../services/location_capture_service.dart';
import '../runtime/runtime_log.dart';
import 'notifications_layer.dart';
import 'storage_layer.dart';

class GpsLayerContext {
  const GpsLayerContext({
    required this.locationCaptureService,
    required this.gpsPolicyService,
    required this.storageContext,
    required this.readPrefsState,
    required this.readSelectedWard,
    required this.readActiveDevice,
    required this.readCurrentWardStorageId,
    required this.readHeadlessRuntimeOwnsCollection,
    required this.readLatestLocationRecord,
    required this.distanceFromLastLocationMeters,
    required this.syncLocationPermissionGrants,
    required this.refreshSystemPermissionState,
    required this.refreshLocalDatabaseState,
    required this.replaceWard,
    required this.notify,
    required this.persistState,
    required this.refreshPlatformRuntime,
    required this.notificationsContext,
  });

  final LocationCaptureService locationCaptureService;
  final GpsPolicyService gpsPolicyService;
  final StorageLayerContext storageContext;
  final AppPrefsState Function() readPrefsState;
  final Ward Function() readSelectedWard;
  final DeviceBinding? Function() readActiveDevice;
  final String Function() readCurrentWardStorageId;
  final bool Function() readHeadlessRuntimeOwnsCollection;
  final DeviceLocationRecord? Function() readLatestLocationRecord;
  final double Function(
    CapturedLocationPoint point,
    DeviceLocationRecord lastLocation,
  ) distanceFromLastLocationMeters;
  final void Function({
    required bool granted,
    required bool backgroundGranted,
  }) syncLocationPermissionGrants;
  final Future<void> Function({bool notify}) refreshSystemPermissionState;
  final Future<void> Function() refreshLocalDatabaseState;
  final void Function(Ward nextWard) replaceWard;
  final void Function() notify;
  final Future<void> Function() persistState;
  final Future<void> Function() refreshPlatformRuntime;
  final NotificationsLayerContext notificationsContext;
}

class GpsLayer {
  GpsLayer._();

  static Future<LocationCaptureResult> captureCurrentLocation(
    GpsLayerContext context,
  ) =>
      _GpsLayerRuntime(context).captureCurrentLocation();

  static void restartPolicyLoop(GpsLayerContext context) =>
      _GpsLayerRuntime(context).restartPolicyLoop();

  static Future<GpsPolicyOutcome> runPolicyTick(GpsLayerContext context) =>
      _GpsLayerRuntime(context).runPolicyTick();
}

class _GpsLayerRuntime {
  const _GpsLayerRuntime(this.context);

  static const String _gpsSourceAdapterId = 'phone_gps';

  final GpsLayerContext context;

  AppPrefsState get _prefsState => context.readPrefsState();
  Ward get _selectedWard => context.readSelectedWard();
  DeviceBinding? get _activeDevice => context.readActiveDevice();
  String get _currentWardStorageId => context.readCurrentWardStorageId();
  bool get _headlessRuntimeOwnsCollection =>
      context.readHeadlessRuntimeOwnsCollection();
  String get _locationPermissionKey =>
      kIsWeb ? 'web.location' : 'android.location';

  Future<LocationCaptureResult> captureCurrentLocation() async {
    runtimeLog(
      'gps',
      'Manual GPS capture requested: enabled=${_prefsState.settings.gpsEnabled}, targetAccuracy=${_prefsState.settings.gpsAccuracyTargetM}m, minDistance=${_prefsState.settings.gpsMinDistanceM}m.',
    );
    if (!_prefsState.settings.gpsEnabled) {
      return _gpsDisabledResult();
    }
    final access = await context.locationCaptureService.inspectAccess();
    runtimeLog(
      'gps',
      'Access snapshot before manual capture: serviceEnabled=${access.serviceEnabled}, permissionGranted=${access.permissionGranted}, backgroundGranted=${access.backgroundGranted}, deniedForever=${access.deniedForever}.',
    );
    final permissionRequestedBefore =
        await AppPrefsStore.hasRequestedPermission(_locationPermissionKey);
    if (!permissionRequestedBefore) {
      await AppPrefsStore.markPermissionRequested(_locationPermissionKey);
    }

    return _captureAndPersistLocation(
      requestPermissionIfNeeded:
          !access.permissionGranted && !access.deniedForever,
      fromPolicyLoop: false,
    );
  }

  void restartPolicyLoop() {
    if (!_prefsState.settings.gpsEnabled) {
      context.gpsPolicyService.stop();
      runtimeLog('gps', 'GPS policy stopped by server/local settings.');
      return;
    }
    runtimeLog(
      'gps',
      kIsWeb
          ? 'Web GPS loop restarted in browser mode.'
          : _headlessRuntimeOwnsCollection
              ? 'Foreground GPS loop restarted in fallback mode while headless runtime owns collection.'
              : 'Foreground GPS loop restarted in active mode.',
    );
    context.gpsPolicyService.restart(
      settings: _prefsState.settings,
      onTick: runPolicyTick,
    );
  }

  Future<GpsPolicyOutcome> runPolicyTick() async {
    if (!_prefsState.settings.gpsEnabled) {
      runtimeLog('gps', 'Policy tick skipped: GPS module disabled.');
      return GpsPolicyOutcome(nextDelay: _standardDelay());
    }
    final access = await context.locationCaptureService.inspectAccess();
    await context.refreshSystemPermissionState(notify: false);

    if (kIsWeb && !access.permissionGranted) {
      final requestedBefore =
          await AppPrefsStore.hasRequestedPermission(_locationPermissionKey);
      if (!requestedBefore) {
        await AppPrefsStore.markPermissionRequested(_locationPermissionKey);
        runtimeLog(
          'gps',
          'Web policy tick is requesting browser geolocation permission on first launch.',
        );
        final result = await _captureAndPersistLocation(
          requestPermissionIfNeeded: true,
          fromPolicyLoop: true,
          silentOnSuccess: true,
        );
        return GpsPolicyOutcome(
          nextDelay: result.isSuccess && !result.meetsAccuracyTarget
              ? _poorAccuracyDelay()
              : _standardDelay(),
        );
      }
    }

    if (!access.serviceEnabled || !access.permissionGranted) {
      runtimeLog(
        'gps',
        'Policy tick skipped: serviceEnabled=${access.serviceEnabled}, permissionGranted=${access.permissionGranted}, backgroundGranted=${access.backgroundGranted}.',
      );
      return GpsPolicyOutcome(nextDelay: _standardDelay());
    }

    if (_headlessRuntimeOwnsCollection && !_shouldRunForegroundFallback()) {
      runtimeLog(
        'gps',
        'Headless runtime owns collection and latest location is still fresh. Foreground fallback skipped.',
      );
      return GpsPolicyOutcome(nextDelay: _nextDelayForLatestLocation());
    }

    if (_headlessRuntimeOwnsCollection) {
      runtimeLog(
        'gps',
        'Headless runtime owns collection but latest location is stale or missing. Running foreground fallback capture.',
      );
    }

    final result = await _captureAndPersistLocation(
      requestPermissionIfNeeded: false,
      fromPolicyLoop: true,
      silentOnSuccess: true,
    );
    return GpsPolicyOutcome(
      nextDelay: result.isSuccess && !result.meetsAccuracyTarget
          ? _poorAccuracyDelay()
          : _standardDelay(),
    );
  }

  Duration _standardDelay() =>
      Duration(seconds: max(1, _prefsState.settings.gpsIntervalSeconds));

  Duration _poorAccuracyDelay() => Duration(
        seconds: max(1, _prefsState.settings.gpsRetryPoorAccuracySeconds),
      );

  Duration _nextDelayForLatestLocation() {
    final latest = context.readLatestLocationRecord();
    if (latest == null) {
      return _standardDelay();
    }
    return latest.accuracyM > _prefsState.settings.gpsAccuracyTargetM
        ? _poorAccuracyDelay()
        : _standardDelay();
  }

  bool _shouldRunForegroundFallback() {
    final latest = context.readLatestLocationRecord();
    if (latest == null) {
      return true;
    }
    final measuredAt = DateTime.tryParse(latest.measuredAtIso)?.toUtc();
    if (measuredAt == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(measuredAt) >=
        _nextDelayForLatestLocation();
  }

  Future<LocationCaptureResult> _captureAndPersistLocation({
    required bool requestPermissionIfNeeded,
    required bool fromPolicyLoop,
    bool silentOnSuccess = false,
  }) async {
    final active = _activeDevice;
    runtimeLog(
      'gps',
      'Capture started: requestPermissionIfNeeded=$requestPermissionIfNeeded, fromPolicyLoop=$fromPolicyLoop, activeDevice=${active?.deviceId ?? 'phone-only'}, source=$_gpsSourceAdapterId.',
    );
    final result = await context.locationCaptureService.captureCurrentPosition(
      _prefsState.settings,
      requestPermissionIfNeeded: requestPermissionIfNeeded,
    );
    runtimeLog(
      'gps',
      'Capture result: status=${result.status.name}, serviceEnabled=${result.serviceEnabled}, permissionGranted=${result.permissionGranted}, backgroundGranted=${result.backgroundGranted}, accuracyOk=${result.meetsAccuracyTarget}, point=${result.point?.coordinateLabel ?? 'none'}. ${result.message}',
    );

    context.syncLocationPermissionGrants(
      granted: result.permissionGranted,
      backgroundGranted: result.backgroundGranted,
    );
    await context.refreshPlatformRuntime();

    if (!result.isSuccess || result.point == null) {
      runtimeLog(
        'gps',
        'Capture failed: ${result.status.name}. ${result.message}',
      );
      if (!fromPolicyLoop &&
          _prefsState.settings.notifyManualSyncNeeded &&
          !silentOnSuccess) {
        await NotificationsLayer.notifyEventIfAllowed(
          context.notificationsContext,
          key: 'manual_sync_needed',
          marker: result.status.name,
          title: 'Watch Guard',
          body: result.message,
          notificationId: 8803,
          minMinutes: 15,
        );
      }
      context.notify();
      await context.persistState();
      return result;
    }

    final point = result.point!;
    final lastLocation = context.readLatestLocationRecord();
    final shouldSkipInsert = result.meetsAccuracyTarget &&
        !fromPolicyLoop &&
        lastLocation != null &&
        context.distanceFromLastLocationMeters(point, lastLocation) <
            _prefsState.settings.gpsMinDistanceM;

    if (!shouldSkipInsert) {
      final record = DeviceLocationRecord(
        id: 'loc-${DateTime.now().microsecondsSinceEpoch}',
        wardId: _currentWardStorageId,
        deviceId: active?.deviceId ?? 'phone-only',
        sourceAdapterId: _gpsSourceAdapterId,
        measuredAtIso: point.measuredAtIso,
        receivedAtIso: DateTime.now().toUtc().toIso8601String(),
        latitude: point.latitude,
        longitude: point.longitude,
        accuracyM: point.accuracyM,
        provider: point.provider,
        uploadState: 'queued',
      );
      final inserted =
          await StorageLayer.insertLocation(context.storageContext, record);
      if (inserted) {
        await context.refreshLocalDatabaseState();
        runtimeLog(
          'gps',
          'Location persisted: ${point.coordinateLabel}, accuracy=${point.accuracyM.toStringAsFixed(0)} m, source=$_gpsSourceAdapterId, activeDevice=${active?.deviceId ?? 'phone-only'}, fromPolicyLoop=$fromPolicyLoop.',
        );
      } else {
        runtimeLog(
          'gps',
          'Location capture skipped by storage because measuredAt=${point.measuredAtIso} is not newer than the latest stored point for this source.',
        );
      }
    } else {
      runtimeLog(
        'gps',
        'Location capture succeeded but insert skipped because distance < ${_prefsState.settings.gpsMinDistanceM} m during manual flow.',
      );
    }

    context.replaceWard(
      _selectedWard.copyWith(
        locationLabel: point.coordinateLabel,
        locationAge: 'только что',
        note: shouldSkipInsert
            ? 'GPS-точка почти не изменилась. Лишняя запись в локальную базу не добавлена.'
            : result.message,
      ),
    );

    if (!fromPolicyLoop &&
        _prefsState.settings.notifyNewData &&
        !silentOnSuccess) {
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'gps_new_data',
        marker: point.measuredAtIso,
        title: 'Watch Guard',
        body: result.message,
        notificationId: 8804,
        minMinutes: 2,
      );
    }

    context.notify();
    await context.persistState();
    return result;
  }

  LocationCaptureResult _gpsDisabledResult() {
    return const LocationCaptureResult(
      status: LocationCaptureStatus.unsupported,
      message: 'GPS module disabled by server/local settings.',
      point: null,
      permissionGranted: false,
      backgroundGranted: false,
      serviceEnabled: false,
      meetsAccuracyTarget: false,
    );
  }
}
