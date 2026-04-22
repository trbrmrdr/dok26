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
}
