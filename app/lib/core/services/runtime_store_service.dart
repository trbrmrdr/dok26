import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/forms.dart';
import '../models/runtime_store_state.dart';
import '../models/ward.dart';

class RuntimeStoreService {
  RuntimeStoreService(this._prefs);

  static const String _runtimeKey = 'watch_guard.runtime_store.v1';
  static const int _maxRecentEvents = 8;

  final SharedPreferences _prefs;

  static Future<RuntimeStoreService> create() async {
    final prefs = await SharedPreferences.getInstance();
    return RuntimeStoreService(prefs);
  }

  RuntimeStoreState loadState() {
    final raw = _prefs.getString(_runtimeKey);
    if (raw == null || raw.isEmpty) {
      return RuntimeStoreState.empty();
    }

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return RuntimeStoreState.fromJson(decoded);
  }

  Future<RuntimeStoreState> recordBoot() {
    return logEvent(
      code: 'app_boot',
      message: 'Приложение поднялось и восстановило локальный runtime store.',
    );
  }

  Future<RuntimeStoreState> registerBinding({
    required DeviceBinding binding,
  }) {
    return _update((current) {
      final next = current.copyWith(
        activeDeviceLabel: binding.watchModel,
        activeAdapterLabel: binding.adapterLabel,
        recentEvents: _pushEvent(
          current.recentEvents,
          _buildEvent(
            code: 'device_binding',
            message:
                'Активное устройство: ${binding.watchModel} через ${binding.adapterLabel}.',
          ),
        ),
      );
      return next;
    });
  }

  Future<RuntimeStoreState> queueWardSnapshot({
    required Ward ward,
    required DeviceBinding? binding,
  }) {
    return _update((current) {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final sourceAdapterId = binding?.adapterId ?? 'unbound';
      final vital = QueuedVitalSample(
        id: 'vital-${DateTime.now().microsecondsSinceEpoch}',
        wardId: ward.id,
        recordedAtIso: nowIso,
        sourceAdapterId: sourceAdapterId,
        pulse: ward.lastPulse,
        spo2: ward.spo2,
        batteryPct: ward.batteryPct,
      );
      final location = QueuedLocationSample(
        id: 'loc-${DateTime.now().microsecondsSinceEpoch}',
        wardId: ward.id,
        recordedAtIso: nowIso,
        locationLabel: ward.locationLabel,
        sourceAdapterId: sourceAdapterId,
      );

      return current.copyWith(
        activeDeviceLabel: binding?.watchModel ?? current.activeDeviceLabel,
        activeAdapterLabel: binding?.adapterLabel ?? current.activeAdapterLabel,
        pendingVitals: <QueuedVitalSample>[vital, ...current.pendingVitals],
        pendingLocations: <QueuedLocationSample>[
          location,
          ...current.pendingLocations,
        ],
        totalVitalsQueued: current.totalVitalsQueued + 1,
        totalLocationsQueued: current.totalLocationsQueued + 1,
        lastQueuedAtIso: nowIso,
        recentEvents: _pushEvent(
          current.recentEvents,
          _buildEvent(
            code: 'queue_snapshot',
            message:
                'Локально поставлен в очередь snapshot для ${ward.name}: pulse ${ward.lastPulse}, точка ${ward.locationLabel}.',
          ),
        ),
      );
    });
  }

  Future<RuntimeStoreState> markUploadAck({
    required String message,
  }) {
    return _update((current) {
      final nextAckCount = current.pendingVitalCount > 0 ||
              current.pendingLocationCount > 0
          ? current.totalUploadsAcked + 1
          : current.totalUploadsAcked;

      return current.copyWith(
        pendingVitals: const <QueuedVitalSample>[],
        pendingLocations: const <QueuedLocationSample>[],
        totalUploadsAcked: nextAckCount,
        lastAckAtIso: DateTime.now().toUtc().toIso8601String(),
        recentEvents: _pushEvent(
          current.recentEvents,
          _buildEvent(
            code: 'server_ack',
            message: message,
          ),
        ),
      );
    });
  }

  Future<RuntimeStoreState> logEvent({
    required String code,
    required String message,
  }) {
    return _update((current) {
      return current.copyWith(
        recentEvents: _pushEvent(
          current.recentEvents,
          _buildEvent(code: code, message: message),
        ),
      );
    });
  }

  Future<RuntimeStoreState> clearDebugTrail() {
    return _update((current) {
      return current.copyWith(
        pendingVitals: const <QueuedVitalSample>[],
        pendingLocations: const <QueuedLocationSample>[],
        recentEvents: const <RuntimeEventRecord>[],
      );
    });
  }

  Future<RuntimeStoreState> _update(
    RuntimeStoreState Function(RuntimeStoreState current) mutate,
  ) async {
    final next = mutate(loadState());
    await _prefs.setString(_runtimeKey, jsonEncode(next.toJson()));
    return next;
  }

  RuntimeEventRecord _buildEvent({
    required String code,
    required String message,
  }) {
    return RuntimeEventRecord(
      id: 'event-${DateTime.now().microsecondsSinceEpoch}',
      code: code,
      message: message,
      occurredAtIso: DateTime.now().toUtc().toIso8601String(),
    );
  }

  List<RuntimeEventRecord> _pushEvent(
    List<RuntimeEventRecord> current,
    RuntimeEventRecord next,
  ) {
    return <RuntimeEventRecord>[
      next,
      ...current,
    ].take(_maxRecentEvents).toList(growable: false);
  }
}

