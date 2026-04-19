import '../models/forms.dart';
import '../models/ward.dart';
import '../services/server_service.dart';
import 'connector_adapter.dart';

class SyncResult {
  const SyncResult({
    required this.ward,
    required this.binding,
    required this.serverStatus,
  });

  final Ward ward;
  final DeviceBinding? binding;
  final ServerSyncResult serverStatus;
}

class SyncCoordinator {
  SyncCoordinator({
    required this.serverService,
    List<ConnectorAdapter>? adapters,
  }) : adapters = adapters ??
            const <ConnectorAdapter>[
              HealthLayerAdapter(),
              VendorSdkAdapter(),
              InternalCompanionAdapter(),
            ];

  final ServerService serverService;
  final List<ConnectorAdapter> adapters;

  ConnectorAdapter adapterById(String adapterId) {
    return adapters.firstWhere((item) => item.id == adapterId,
        orElse: () => adapters.first);
  }

  Future<DeviceBinding> connect({
    required String adapterId,
    required ControlForm controlForm,
  }) {
    final adapter = adapterById(adapterId);
    if (!adapter.productionReady) {
      throw StateError(
        'Реальный коннектор для слоя "${adapter.label}" ещё не подключён.',
      );
    }
    return adapter.connect(controlForm);
  }

  Future<SyncResult> syncWard({
    required String adapterId,
    required Ward ward,
    required DeviceBinding? currentBinding,
  }) async {
    final adapter = adapterById(adapterId);
    if (currentBinding == null) {
      throw StateError('Нет активного устройства для синхронизации.');
    }
    if (!currentBinding.isTestDevice && !adapter.productionReady) {
      throw StateError(
        'Реальная синхронизация через "${adapter.label}" ещё не подключена.',
      );
    }
    final payload = await adapter.fetchLatest(ward);
    final nextWard = ward.copyWith(
      online: true,
      lastPulse: payload.lastPulse,
      spo2: payload.spo2,
      batteryPct: payload.batteryPct,
      syncAge: payload.sampleAge,
      locationAge: payload.locationAge,
      note: payload.note,
      pulseHistory: <int>[
        ...ward.pulseHistory.skip(1),
        payload.lastPulse,
      ],
    );
    final serverStatus = await serverService.syncWard(
      ward: nextWard,
      binding: currentBinding,
    );
    return SyncResult(
      ward: nextWard,
      binding: currentBinding,
      serverStatus: serverStatus,
    );
  }

  Future<ServerSyncResult> sendSos({
    required Ward ward,
    required DeviceBinding? currentBinding,
  }) {
    return serverService.sendSos(ward: ward, binding: currentBinding);
  }
}
