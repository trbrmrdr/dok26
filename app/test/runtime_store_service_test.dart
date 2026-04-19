import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watch_guard_flutter/core/models/app_snapshot.dart';
import 'package:watch_guard_flutter/core/models/forms.dart';
import 'package:watch_guard_flutter/core/services/runtime_store_service.dart';

void main() {
  test('runtime store queues and acknowledges ward snapshot', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final service = await RuntimeStoreService.create();
    final ward = AppSnapshot.seed().selectedWard;
    const binding = DeviceBinding(
      deviceId: 'dev-test-1',
      adapterId: 'health_layer',
      adapterLabel: 'Health Layer',
      layerLabel: 'L1',
      watchModel: 'HAYLOU RT / LS05s',
      firmwareVersion: '1.0.0',
      isConnected: true,
      batteryPct: 80,
      statusText: 'connected',
      platform: 'android',
      companionApp: 'Haylou Fun',
      bluetoothName: 'HAYLOU RT',
      addedAtIso: '2026-04-18T10:00:00Z',
      lastSyncAtIso: null,
      isTestDevice: false,
    );

    final bootState = await service.recordBoot();
    expect(bootState.recentEvents.first.code, 'app_boot');

    final queuedState = await service.queueWardSnapshot(
      ward: ward,
      binding: binding,
    );
    expect(queuedState.pendingVitalCount, 1);
    expect(queuedState.pendingLocationCount, 1);
    expect(queuedState.totalVitalsQueued, 1);
    expect(queuedState.totalLocationsQueued, 1);
    expect(queuedState.activeDeviceLabel, binding.watchModel);

    final ackedState = await service.markUploadAck(
      message: 'Server подтвердил приём snapshot.',
    );
    expect(ackedState.pendingVitalCount, 0);
    expect(ackedState.pendingLocationCount, 0);
    expect(ackedState.totalUploadsAcked, 1);
    expect(ackedState.lastAckAtIso, isNotNull);
  });
}
