enum DeviceScanStatus {
  ok,
  unsupported,
  permissionsRequired,
  bluetoothDisabled,
  error,
}

enum DevicePairStatus {
  paired,
  alreadyBonded,
  failed,
  timeout,
  permissionsRequired,
  bluetoothDisabled,
  unsupported,
  error,
}

enum DeviceSessionStatus {
  connected,
  disconnected,
  timeout,
  permissionsRequired,
  bluetoothDisabled,
  unsupported,
  failed,
  error,
}

enum DeviceMetricsStatus {
  ok,
  partial,
  rateLimited,
  timeout,
  permissionsRequired,
  bluetoothDisabled,
  unsupported,
  failed,
  error,
}

class DiscoveredDevice {
  const DiscoveredDevice({
    required this.deviceId,
    required this.name,
    required this.address,
    required this.rssi,
    required this.isConnectable,
    required this.isBonded,
    required this.isConnected,
    required this.platform,
    required this.source,
    required this.seenAtIso,
  });

  final String deviceId;
  final String name;
  final String address;
  final int? rssi;
  final bool? isConnectable;
  final bool isBonded;
  final bool isConnected;
  final String platform;
  final String source;
  final String seenAtIso;

  String get displayName => name.trim().isEmpty ? 'Без имени' : name.trim();

  factory DiscoveredDevice.fromMap(Map<String, dynamic> map) {
    return DiscoveredDevice(
      deviceId: map['deviceId'] as String? ?? map['address'] as String? ?? '',
      name: map['name'] as String? ?? '',
      address: map['address'] as String? ?? '',
      rssi: (map['rssi'] as num?)?.toInt(),
      isConnectable: map['isConnectable'] as bool?,
      isBonded: map['isBonded'] as bool? ?? false,
      isConnected: map['isConnected'] as bool? ?? false,
      platform: map['platform'] as String? ?? 'android',
      source: map['source'] as String? ?? 'unknown',
      seenAtIso: map['seenAtIso'] as String? ?? '',
    );
  }
}

class DeviceScanResult {
  const DeviceScanResult({
    required this.status,
    required this.message,
    required this.devices,
    required this.missingPermissions,
  });

  final DeviceScanStatus status;
  final String message;
  final List<DiscoveredDevice> devices;
  final List<String> missingPermissions;

  bool get isOk => status == DeviceScanStatus.ok;
  bool get hasDevices => devices.isNotEmpty;

  factory DeviceScanResult.fromMap(Map<String, dynamic> map) {
    final rawStatus = map['status'] as String? ?? 'error';
    final status = switch (rawStatus) {
      'ok' => DeviceScanStatus.ok,
      'unsupported' => DeviceScanStatus.unsupported,
      'permissions_required' => DeviceScanStatus.permissionsRequired,
      'bluetooth_disabled' => DeviceScanStatus.bluetoothDisabled,
      _ => DeviceScanStatus.error,
    };

    return DeviceScanResult(
      status: status,
      message: map['message'] as String? ?? '',
      devices: ((map['devices'] as List<dynamic>? ?? <dynamic>[])
          .map((item) => DiscoveredDevice.fromMap(
                (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
              ))).toList(growable: false),
      missingPermissions:
          ((map['missingPermissions'] as List<dynamic>? ?? <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
    );
  }

  factory DeviceScanResult.unsupported(String message) {
    return DeviceScanResult(
      status: DeviceScanStatus.unsupported,
      message: message,
      devices: const <DiscoveredDevice>[],
      missingPermissions: const <String>[],
    );
  }

  factory DeviceScanResult.error(String message) {
    return DeviceScanResult(
      status: DeviceScanStatus.error,
      message: message,
      devices: const <DiscoveredDevice>[],
      missingPermissions: const <String>[],
    );
  }
}

class DevicePairResult {
  const DevicePairResult({
    required this.status,
    required this.message,
    required this.device,
    required this.missingPermissions,
  });

  final DevicePairStatus status;
  final String message;
  final DiscoveredDevice? device;
  final List<String> missingPermissions;

  bool get isSuccess =>
      status == DevicePairStatus.paired ||
      status == DevicePairStatus.alreadyBonded;

  factory DevicePairResult.fromMap(Map<String, dynamic> map) {
    final rawStatus = map['status'] as String? ?? 'error';
    final status = switch (rawStatus) {
      'paired' => DevicePairStatus.paired,
      'already_bonded' => DevicePairStatus.alreadyBonded,
      'failed' => DevicePairStatus.failed,
      'timeout' => DevicePairStatus.timeout,
      'permissions_required' => DevicePairStatus.permissionsRequired,
      'bluetooth_disabled' => DevicePairStatus.bluetoothDisabled,
      'unsupported' => DevicePairStatus.unsupported,
      _ => DevicePairStatus.error,
    };

    final rawDevice = map['device'] as Map<dynamic, dynamic>?;
    return DevicePairResult(
      status: status,
      message: map['message'] as String? ?? '',
      device: rawDevice == null
          ? null
          : DiscoveredDevice.fromMap(rawDevice.cast<String, dynamic>()),
      missingPermissions:
          ((map['missingPermissions'] as List<dynamic>? ?? <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
    );
  }

  factory DevicePairResult.error(String message) {
    return DevicePairResult(
      status: DevicePairStatus.error,
      message: message,
      device: null,
      missingPermissions: const <String>[],
    );
  }
}

class BleGattCharacteristicInfo {
  const BleGattCharacteristicInfo({
    required this.uuid,
    required this.propertiesLabel,
  });

  final String uuid;
  final String propertiesLabel;

  factory BleGattCharacteristicInfo.fromMap(Map<String, dynamic> map) {
    return BleGattCharacteristicInfo(
      uuid: map['uuid'] as String? ?? '',
      propertiesLabel: map['propertiesLabel'] as String? ?? '',
    );
  }
}

class BleGattServiceInfo {
  const BleGattServiceInfo({
    required this.uuid,
    required this.isPrimary,
    required this.characteristics,
  });

  final String uuid;
  final bool isPrimary;
  final List<BleGattCharacteristicInfo> characteristics;

  int get characteristicCount => characteristics.length;

  factory BleGattServiceInfo.fromMap(Map<String, dynamic> map) {
    return BleGattServiceInfo(
      uuid: map['uuid'] as String? ?? '',
      isPrimary: map['isPrimary'] as bool? ?? true,
      characteristics:
          ((map['characteristics'] as List<dynamic>? ?? <dynamic>[]).map(
        (item) => BleGattCharacteristicInfo.fromMap(
          (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ),
      )).toList(growable: false),
    );
  }
}

class DeviceSessionResult {
  const DeviceSessionResult({
    required this.status,
    required this.message,
    required this.device,
    required this.services,
    required this.missingPermissions,
  });

  final DeviceSessionStatus status;
  final String message;
  final DiscoveredDevice? device;
  final List<BleGattServiceInfo> services;
  final List<String> missingPermissions;

  bool get isSuccess => status == DeviceSessionStatus.connected;
  int get serviceCount => services.length;
  int get characteristicCount =>
      services.fold<int>(0, (sum, item) => sum + item.characteristicCount);

  factory DeviceSessionResult.fromMap(Map<String, dynamic> map) {
    final rawStatus = map['status'] as String? ?? 'error';
    final status = switch (rawStatus) {
      'connected' => DeviceSessionStatus.connected,
      'disconnected' => DeviceSessionStatus.disconnected,
      'timeout' => DeviceSessionStatus.timeout,
      'permissions_required' => DeviceSessionStatus.permissionsRequired,
      'bluetooth_disabled' => DeviceSessionStatus.bluetoothDisabled,
      'unsupported' => DeviceSessionStatus.unsupported,
      'failed' => DeviceSessionStatus.failed,
      _ => DeviceSessionStatus.error,
    };

    final rawDevice = map['device'] as Map<dynamic, dynamic>?;
    return DeviceSessionResult(
      status: status,
      message: map['message'] as String? ?? '',
      device: rawDevice == null
          ? null
          : DiscoveredDevice.fromMap(rawDevice.cast<String, dynamic>()),
      services: ((map['services'] as List<dynamic>? ?? <dynamic>[]).map(
        (item) => BleGattServiceInfo.fromMap(
          (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ),
      )).toList(growable: false),
      missingPermissions:
          ((map['missingPermissions'] as List<dynamic>? ?? <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
    );
  }

  factory DeviceSessionResult.error(String message) {
    return DeviceSessionResult(
      status: DeviceSessionStatus.error,
      message: message,
      device: null,
      services: const <BleGattServiceInfo>[],
      missingPermissions: const <String>[],
    );
  }
}

class DeviceMetricsResult {
  const DeviceMetricsResult({
    required this.status,
    required this.message,
    required this.device,
    required this.services,
    required this.samples,
    required this.missingPermissions,
    required this.sampledAtIso,
    required this.batteryPct,
    required this.heartRate,
    required this.spo2,
    required this.steps,
    required this.activeCaloriesKcal,
    required this.totalCaloriesKcal,
    required this.sourcePackageName,
    required this.sourceLabel,
    required this.hasBatteryService,
    required this.hasHeartRateService,
    required this.hasPulseOxService,
  });

  final DeviceMetricsStatus status;
  final String message;
  final DiscoveredDevice? device;
  final List<BleGattServiceInfo> services;
  final List<BleMetricSample> samples;
  final List<String> missingPermissions;
  final String sampledAtIso;
  final int? batteryPct;
  final int? heartRate;
  final int? spo2;
  final int? steps;
  final int? activeCaloriesKcal;
  final int? totalCaloriesKcal;
  final String? sourcePackageName;
  final String? sourceLabel;
  final bool hasBatteryService;
  final bool hasHeartRateService;
  final bool hasPulseOxService;

  bool get isSuccess =>
      status == DeviceMetricsStatus.ok || status == DeviceMetricsStatus.partial;

  bool get hasAnyMetrics =>
      batteryPct != null ||
      heartRate != null ||
      spo2 != null ||
      steps != null ||
      activeCaloriesKcal != null ||
      totalCaloriesKcal != null;

  factory DeviceMetricsResult.fromMap(Map<String, dynamic> map) {
    final rawStatus = map['status'] as String? ?? 'error';
    final status = switch (rawStatus) {
      'ok' => DeviceMetricsStatus.ok,
      'partial' => DeviceMetricsStatus.partial,
      'rate_limited' => DeviceMetricsStatus.rateLimited,
      'timeout' => DeviceMetricsStatus.timeout,
      'permissions_required' => DeviceMetricsStatus.permissionsRequired,
      'bluetooth_disabled' => DeviceMetricsStatus.bluetoothDisabled,
      'unsupported' => DeviceMetricsStatus.unsupported,
      'failed' => DeviceMetricsStatus.failed,
      _ => DeviceMetricsStatus.error,
    };

    final rawDevice = map['device'] as Map<dynamic, dynamic>?;
    return DeviceMetricsResult(
      status: status,
      message: map['message'] as String? ?? '',
      device: rawDevice == null
          ? null
          : DiscoveredDevice.fromMap(rawDevice.cast<String, dynamic>()),
      services: ((map['services'] as List<dynamic>? ?? <dynamic>[]).map(
        (item) => BleGattServiceInfo.fromMap(
          (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ),
      )).toList(growable: false),
      samples: ((map['samples'] as List<dynamic>? ?? <dynamic>[]).map(
        (item) => BleMetricSample.fromMap(
          (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ),
      )).toList(growable: false),
      missingPermissions:
          ((map['missingPermissions'] as List<dynamic>? ?? <dynamic>[])
              .map((item) => item.toString())).toList(growable: false),
      sampledAtIso: map['sampledAtIso'] as String? ?? '',
      batteryPct: (map['batteryPct'] as num?)?.toInt(),
      heartRate: (map['heartRate'] as num?)?.toInt(),
      spo2: (map['spo2'] as num?)?.toInt(),
      steps: (map['steps'] as num?)?.toInt(),
      activeCaloriesKcal: (map['activeCaloriesKcal'] as num?)?.toInt(),
      totalCaloriesKcal: (map['totalCaloriesKcal'] as num?)?.toInt(),
      sourcePackageName: map['sourcePackageName'] as String?,
      sourceLabel: map['sourceLabel'] as String?,
      hasBatteryService: map['hasBatteryService'] == true,
      hasHeartRateService: map['hasHeartRateService'] == true,
      hasPulseOxService: map['hasPulseOxService'] == true,
    );
  }

  factory DeviceMetricsResult.error(String message) {
    return DeviceMetricsResult(
      status: DeviceMetricsStatus.error,
      message: message,
      device: null,
      services: const <BleGattServiceInfo>[],
      samples: const <BleMetricSample>[],
      missingPermissions: const <String>[],
      sampledAtIso: '',
      batteryPct: null,
      heartRate: null,
      spo2: null,
      steps: null,
      activeCaloriesKcal: null,
      totalCaloriesKcal: null,
      sourcePackageName: null,
      sourceLabel: null,
      hasBatteryService: false,
      hasHeartRateService: false,
      hasPulseOxService: false,
    );
  }
}

class BleMetricSample {
  const BleMetricSample({
    required this.sampledAtIso,
    required this.source,
    required this.heartRate,
    required this.spo2,
    required this.batteryPct,
    required this.steps,
    required this.activeCaloriesKcal,
    required this.totalCaloriesKcal,
    required this.sourcePackageName,
    required this.sourceLabel,
  });

  final String sampledAtIso;
  final String source;
  final int? heartRate;
  final int? spo2;
  final int? batteryPct;
  final int? steps;
  final int? activeCaloriesKcal;
  final int? totalCaloriesKcal;
  final String? sourcePackageName;
  final String? sourceLabel;

  bool get hasAnyMetric =>
      heartRate != null ||
      spo2 != null ||
      batteryPct != null ||
      steps != null ||
      activeCaloriesKcal != null ||
      totalCaloriesKcal != null;

  factory BleMetricSample.fromMap(Map<String, dynamic> map) {
    return BleMetricSample(
      sampledAtIso: map['sampledAtIso'] as String? ?? '',
      source: map['source'] as String? ?? 'ble',
      heartRate: (map['heartRate'] as num?)?.toInt(),
      spo2: (map['spo2'] as num?)?.toInt(),
      batteryPct: (map['batteryPct'] as num?)?.toInt(),
      steps: (map['steps'] as num?)?.toInt(),
      activeCaloriesKcal: (map['activeCaloriesKcal'] as num?)?.toInt(),
      totalCaloriesKcal: (map['totalCaloriesKcal'] as num?)?.toInt(),
      sourcePackageName: map['sourcePackageName'] as String?,
      sourceLabel: map['sourceLabel'] as String?,
    );
  }
}
