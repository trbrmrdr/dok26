import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/forms.dart';
import '../models/local_records.dart';
import '../models/ward.dart';
import '../services/gps_policy_service.dart';
import '../services/local_cache_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import 'notifications_layer.dart';
import 'storage_layer.dart';

class GpsLayerContext {
  const GpsLayerContext({
    required this.locationCaptureService,
    required this.platformBridgeService,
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
  final PlatformBridgeService platformBridgeService;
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
  )
  distanceFromLastLocationMeters;
  final void Function({
    required bool granted,
    required bool backgroundGranted,
  })
  syncLocationPermissionGrants;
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
  ) => _GpsLayerRuntime(context).captureCurrentLocation();

  static void restartPolicyLoop(GpsLayerContext context) =>
      _GpsLayerRuntime(context).restartPolicyLoop();

  static Future<GpsPolicyOutcome> runPolicyTick(GpsLayerContext context) =>
      _GpsLayerRuntime(context).runPolicyTick();
}

class _GpsLayerRuntime {
  const _GpsLayerRuntime(this.context);

  final GpsLayerContext context;

  AppPrefsState get _prefsState => context.readPrefsState();
  Ward get _selectedWard => context.readSelectedWard();
  DeviceBinding? get _activeDevice => context.readActiveDevice();
  String get _currentWardStorageId => context.readCurrentWardStorageId();
  bool get _headlessRuntimeOwnsCollection =>
      context.readHeadlessRuntimeOwnsCollection();

  Future<LocationCaptureResult> captureCurrentLocation() async {
    final permissionRequestedBefore =
        await AppPrefsStore.hasRequestedPermission('android.location');
    if (!permissionRequestedBefore) {
      await AppPrefsStore.markPermissionRequested('android.location');
    }

    return _captureAndPersistLocation(
      requestPermissionIfNeeded: !permissionRequestedBefore,
      fromPolicyLoop: false,
    );
  }

  void restartPolicyLoop() {
    if (kIsWeb || _headlessRuntimeOwnsCollection) {
      context.gpsPolicyService.stop();
      return;
    }

    context.gpsPolicyService.restart(
      settings: _prefsState.settings,
      onTick: runPolicyTick,
    );
  }

  Future<GpsPolicyOutcome> runPolicyTick() async {
    final access = await context.locationCaptureService.inspectAccess();
    await context.refreshSystemPermissionState(notify: false);

    if (!access.serviceEnabled || !access.permissionGranted) {
      return GpsPolicyOutcome(nextDelay: _standardDelay());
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
      Duration(minutes: max(1, _prefsState.settings.gpsIntervalMinutes));

  Duration _poorAccuracyDelay() => Duration(
        minutes: max(1, _prefsState.settings.gpsRetryPoorAccuracyMinutes),
      );

  Future<LocationCaptureResult> _captureAndPersistLocation({
    required bool requestPermissionIfNeeded,
    required bool fromPolicyLoop,
    bool silentOnSuccess = false,
  }) async {
    final active = _activeDevice;
    final result = await context.locationCaptureService.captureCurrentPosition(
      _prefsState.settings,
      requestPermissionIfNeeded: requestPermissionIfNeeded,
    );

    context.syncLocationPermissionGrants(
      granted: result.permissionGranted,
      backgroundGranted: result.backgroundGranted,
    );
    await context.refreshPlatformRuntime();

    if (!result.isSuccess || result.point == null) {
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
        lastLocation != null &&
        context.distanceFromLastLocationMeters(point, lastLocation) <
            _prefsState.settings.gpsMinDistanceM;

    if (!shouldSkipInsert) {
      final record = DeviceLocationRecord(
        id: 'loc-${DateTime.now().microsecondsSinceEpoch}',
        wardId: _currentWardStorageId,
        deviceId: active?.deviceId ?? 'phone-only',
        sourceAdapterId: active?.adapterId ?? 'gps_only',
        measuredAtIso: point.measuredAtIso,
        receivedAtIso: DateTime.now().toUtc().toIso8601String(),
        latitude: point.latitude,
        longitude: point.longitude,
        accuracyM: point.accuracyM,
        provider: point.provider,
        uploadState: 'queued',
      );
      await StorageLayer.insertLocation(context.storageContext, record);
      await context.refreshLocalDatabaseState();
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
}
