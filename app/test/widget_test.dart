import 'package:flutter_test/flutter_test.dart';
import 'package:watch_guard_flutter/core/models/app_snapshot.dart';

void main() {
  test('seed snapshot contains demo wards', () {
    final snapshot = AppSnapshot.seed();
    expect(snapshot.wards, isNotEmpty);
    expect(snapshot.selectedWard.name, contains('Иванов'));
    expect(snapshot.activeDeviceId, isNull);
    expect(snapshot.connectedDevices, isEmpty);
    expect(snapshot.permissionGrants, isNotEmpty);
  });
}
