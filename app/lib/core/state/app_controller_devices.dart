part of 'app_controller.dart';

class AppControllerDevices {
  const AppControllerDevices(this.controller);

  final AppController controller;

  Future<void> addTestDeviceForDebug() =>
      WatchLayer.addTestDeviceForDebug(controller._watchLayerContext);

  Future<void> addScannedDevice(DiscoveredDevice device) =>
      WatchLayer.addScannedDevice(controller._watchLayerContext, device);

  Future<DevicePairResult> pairDiscoveredDevice(DiscoveredDevice device) =>
      WatchLayer.pairDiscoveredDevice(controller._watchLayerContext, device);

  Future<void> refreshActiveDeviceRuntimeState() =>
      WatchLayer.refreshActiveDeviceRuntimeState(controller._watchLayerContext);

  Future<void> pairActiveDevice() =>
      WatchLayer.pairActiveDevice(controller._watchLayerContext);

  Future<void> openActiveBleSession() =>
      WatchLayer.openActiveBleSession(controller._watchLayerContext);

  Future<DeviceScanResult> startDeviceScan() =>
      WatchLayer.startDeviceScan(controller._watchLayerContext);

  Future<void> openBluetoothSettings() =>
      WatchLayer.openBluetoothSettings(controller._watchLayerContext);

  Future<void> refreshSelectedWard() =>
      WatchLayer.refreshSelectedWard(controller._watchLayerContext);
}
