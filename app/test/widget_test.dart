import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/forms.dart';
import 'package:watch_guard_flutter/core/models/ward.dart';

void main() {
  test('seed runtime state starts empty for production flow', () {
    final prefsState = AppPrefsState.seed();
    final uiSummary = UiSummaryState.seed();
    final deviceRuntime = DeviceRuntimeState.empty();

    expect(uiSummary.wards, isEmpty);
    expect(uiSummary.selectedWard.name, 'Данные ещё не получены');
    expect(deviceRuntime.activeDeviceId, isNull);
    expect(deviceRuntime.connectedDevices, isEmpty);
    expect(deviceRuntime.permissionGrants, isEmpty);
    expect(prefsState.controlForm.watchModel, isEmpty);
  });

  test('legacy test devices are not restored into production runtime', () {
    final runtime = DeviceRuntimeState.fromJson(<String, dynamic>{
      'selectedAdapterId': 'vendor_sdk',
      'activeDeviceId': 'test-old',
      'permissionGrants': <String, bool>{},
      'deviceBinding': <String, dynamic>{
        'deviceId': 'test-old',
        'adapterId': 'vendor_sdk',
        'adapterLabel': 'Vendor SDK / BLE',
        'layerLabel': 'L2',
        'watchModel': 'Legacy test watch',
        'firmwareVersion': '',
        'isConnected': true,
        'batteryPct': 95,
        'statusText': '',
        'platform': 'android',
        'companionApp': '',
        'bluetoothName': '',
        'addedAtIso': '',
        'lastSyncAtIso': null,
        'isTestDevice': true,
      },
      'connectedDevices': <Map<String, dynamic>>[
        <String, dynamic>{
          'deviceId': 'test-old',
          'adapterId': 'vendor_sdk',
          'adapterLabel': 'Vendor SDK / BLE',
          'layerLabel': 'L2',
          'watchModel': 'Legacy test watch',
          'firmwareVersion': '',
          'isConnected': true,
          'batteryPct': 95,
          'statusText': '',
          'platform': 'android',
          'companionApp': '',
          'bluetoothName': '',
          'addedAtIso': '',
          'lastSyncAtIso': null,
          'isTestDevice': true,
        },
        <String, dynamic>{
          'deviceId': 'real-device',
          'adapterId': 'vendor_sdk',
          'adapterLabel': 'Vendor SDK / BLE',
          'layerLabel': 'L2',
          'watchModel': 'Real watch',
          'firmwareVersion': '',
          'isConnected': true,
          'batteryPct': 67,
          'statusText': '',
          'platform': 'android',
          'companionApp': '',
          'bluetoothName': '',
          'addedAtIso': '',
          'lastSyncAtIso': null,
          'isTestDevice': false,
        },
      ],
    });

    expect(runtime.connectedDevices, hasLength(1));
    expect(runtime.connectedDevices.single.deviceId, 'real-device');
    expect(runtime.deviceBinding, isNull);
    expect(runtime.activeDeviceId, 'real-device');
  });
}
