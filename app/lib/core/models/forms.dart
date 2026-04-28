class ControlForm {
  const ControlForm({
    required this.fullName,
    required this.phone,
    required this.watchModel,
    required this.sourceType,
    required this.emergencyContact,
    required this.emergencyPhone,
    required this.medicalNote,
  });

  final String fullName;
  final String phone;
  final String watchModel;
  final String sourceType;
  final String emergencyContact;
  final String emergencyPhone;
  final String medicalNote;

  ControlForm copyWith({
    String? fullName,
    String? phone,
    String? watchModel,
    String? sourceType,
    String? emergencyContact,
    String? emergencyPhone,
    String? medicalNote,
  }) {
    return ControlForm(
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      watchModel: watchModel ?? this.watchModel,
      sourceType: sourceType ?? this.sourceType,
      emergencyContact: emergencyContact ?? this.emergencyContact,
      emergencyPhone: emergencyPhone ?? this.emergencyPhone,
      medicalNote: medicalNote ?? this.medicalNote,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fullName': fullName,
        'phone': phone,
        'watchModel': watchModel,
        'sourceType': sourceType,
        'emergencyContact': emergencyContact,
        'emergencyPhone': emergencyPhone,
        'medicalNote': medicalNote,
      };

  factory ControlForm.fromJson(Map<String, dynamic> json) => ControlForm(
        fullName: json['fullName'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        watchModel: json['watchModel'] as String? ?? '',
        sourceType: json['sourceType'] as String? ?? '',
        emergencyContact: json['emergencyContact'] as String? ?? '',
        emergencyPhone: json['emergencyPhone'] as String? ?? '',
        medicalNote: json['medicalNote'] as String? ?? '',
      );
}

class TrustForm {
  const TrustForm({
    required this.fullName,
    required this.relationType,
    required this.channel,
    required this.phone,
    required this.email,
    required this.canViewLocation,
    required this.canReceiveAlerts,
    required this.canCall,
  });

  final String fullName;
  final String relationType;
  final String channel;
  final String phone;
  final String email;
  final bool canViewLocation;
  final bool canReceiveAlerts;
  final bool canCall;

  TrustForm copyWith({
    String? fullName,
    String? relationType,
    String? channel,
    String? phone,
    String? email,
    bool? canViewLocation,
    bool? canReceiveAlerts,
    bool? canCall,
  }) {
    return TrustForm(
      fullName: fullName ?? this.fullName,
      relationType: relationType ?? this.relationType,
      channel: channel ?? this.channel,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      canViewLocation: canViewLocation ?? this.canViewLocation,
      canReceiveAlerts: canReceiveAlerts ?? this.canReceiveAlerts,
      canCall: canCall ?? this.canCall,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'fullName': fullName,
        'relationType': relationType,
        'channel': channel,
        'phone': phone,
        'email': email,
        'canViewLocation': canViewLocation,
        'canReceiveAlerts': canReceiveAlerts,
        'canCall': canCall,
      };

  factory TrustForm.fromJson(Map<String, dynamic> json) => TrustForm(
        fullName: json['fullName'] as String? ?? '',
        relationType: json['relationType'] as String? ?? '',
        channel: json['channel'] as String? ?? '',
        phone: json['phone'] as String? ?? '',
        email: json['email'] as String? ?? '',
        canViewLocation: json['canViewLocation'] as bool? ?? false,
        canReceiveAlerts: json['canReceiveAlerts'] as bool? ?? false,
        canCall: json['canCall'] as bool? ?? false,
      );
}

class AppSettings {
  const AppSettings({
    required this.pushEnabled,
    required this.telegramFallback,
    required this.geofenceAlerts,
    required this.weeklyDigest,
    required this.latestSyncMinutes,
    required this.historySyncMinutes,
    required this.alertsInstantly,
    required this.gpsIntervalMinutes,
    required this.gpsAccuracyTargetM,
    required this.gpsRetryPoorAccuracyMinutes,
    required this.gpsMinDistanceM,
    required this.uploadEnabled,
    required this.serverBaseUrl,
    required this.serverIngestKey,
    required this.serverDeviceKey,
    required this.serverStableDeviceKey,
    required this.uploadIntervalMinutes,
    required this.uploadMaxBatchAgeMinutes,
    required this.uploadTargetChunkSize,
    required this.uploadMaxChunkSize,
    required this.notifyNewData,
    required this.notifyUploadSuccess,
    required this.notifyManualSyncNeeded,
    required this.notifyAppRestartedDev,
    required this.allowDemoData,
  });

  final bool pushEnabled;
  final bool telegramFallback;
  final bool geofenceAlerts;
  final bool weeklyDigest;
  final int latestSyncMinutes;
  final int historySyncMinutes;
  final bool alertsInstantly;
  final int gpsIntervalMinutes;
  final int gpsAccuracyTargetM;
  final int gpsRetryPoorAccuracyMinutes;
  final int gpsMinDistanceM;
  final bool uploadEnabled;
  final String serverBaseUrl;
  final String serverIngestKey;
  final String serverDeviceKey;
  final String serverStableDeviceKey;
  final int uploadIntervalMinutes;
  final int uploadMaxBatchAgeMinutes;
  final int uploadTargetChunkSize;
  final int uploadMaxChunkSize;
  final bool notifyNewData;
  final bool notifyUploadSuccess;
  final bool notifyManualSyncNeeded;
  final bool notifyAppRestartedDev;
  final bool allowDemoData;

  AppSettings copyWith({
    bool? pushEnabled,
    bool? telegramFallback,
    bool? geofenceAlerts,
    bool? weeklyDigest,
    int? latestSyncMinutes,
    int? historySyncMinutes,
    bool? alertsInstantly,
    int? gpsIntervalMinutes,
    int? gpsAccuracyTargetM,
    int? gpsRetryPoorAccuracyMinutes,
    int? gpsMinDistanceM,
    bool? uploadEnabled,
    String? serverBaseUrl,
    String? serverIngestKey,
    String? serverDeviceKey,
    String? serverStableDeviceKey,
    int? uploadIntervalMinutes,
    int? uploadMaxBatchAgeMinutes,
    int? uploadTargetChunkSize,
    int? uploadMaxChunkSize,
    bool? notifyNewData,
    bool? notifyUploadSuccess,
    bool? notifyManualSyncNeeded,
    bool? notifyAppRestartedDev,
    bool? allowDemoData,
  }) {
    return AppSettings(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      telegramFallback: telegramFallback ?? this.telegramFallback,
      geofenceAlerts: geofenceAlerts ?? this.geofenceAlerts,
      weeklyDigest: weeklyDigest ?? this.weeklyDigest,
      latestSyncMinutes: latestSyncMinutes ?? this.latestSyncMinutes,
      historySyncMinutes: historySyncMinutes ?? this.historySyncMinutes,
      alertsInstantly: alertsInstantly ?? this.alertsInstantly,
      gpsIntervalMinutes: gpsIntervalMinutes ?? this.gpsIntervalMinutes,
      gpsAccuracyTargetM: gpsAccuracyTargetM ?? this.gpsAccuracyTargetM,
      gpsRetryPoorAccuracyMinutes:
          gpsRetryPoorAccuracyMinutes ?? this.gpsRetryPoorAccuracyMinutes,
      gpsMinDistanceM: gpsMinDistanceM ?? this.gpsMinDistanceM,
      uploadEnabled: uploadEnabled ?? this.uploadEnabled,
      serverBaseUrl: serverBaseUrl ?? this.serverBaseUrl,
      serverIngestKey: serverIngestKey ?? this.serverIngestKey,
      serverDeviceKey: serverDeviceKey ?? this.serverDeviceKey,
      serverStableDeviceKey:
          serverStableDeviceKey ?? this.serverStableDeviceKey,
      uploadIntervalMinutes:
          uploadIntervalMinutes ?? this.uploadIntervalMinutes,
      uploadMaxBatchAgeMinutes:
          uploadMaxBatchAgeMinutes ?? this.uploadMaxBatchAgeMinutes,
      uploadTargetChunkSize:
          uploadTargetChunkSize ?? this.uploadTargetChunkSize,
      uploadMaxChunkSize: uploadMaxChunkSize ?? this.uploadMaxChunkSize,
      notifyNewData: notifyNewData ?? this.notifyNewData,
      notifyUploadSuccess: notifyUploadSuccess ?? this.notifyUploadSuccess,
      notifyManualSyncNeeded:
          notifyManualSyncNeeded ?? this.notifyManualSyncNeeded,
      notifyAppRestartedDev:
          notifyAppRestartedDev ?? this.notifyAppRestartedDev,
      allowDemoData: allowDemoData ?? this.allowDemoData,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pushEnabled': pushEnabled,
        'telegramFallback': telegramFallback,
        'geofenceAlerts': geofenceAlerts,
        'weeklyDigest': weeklyDigest,
        'latestSyncMinutes': latestSyncMinutes,
        'historySyncMinutes': historySyncMinutes,
        'alertsInstantly': alertsInstantly,
        'gpsIntervalMinutes': gpsIntervalMinutes,
        'gpsAccuracyTargetM': gpsAccuracyTargetM,
        'gpsRetryPoorAccuracyMinutes': gpsRetryPoorAccuracyMinutes,
        'gpsMinDistanceM': gpsMinDistanceM,
        'uploadEnabled': uploadEnabled,
        'serverBaseUrl': serverBaseUrl,
        'serverIngestKey': serverIngestKey,
        'serverDeviceKey': serverDeviceKey,
        'serverStableDeviceKey': serverStableDeviceKey,
        'uploadIntervalMinutes': uploadIntervalMinutes,
        'uploadMaxBatchAgeMinutes': uploadMaxBatchAgeMinutes,
        'uploadTargetChunkSize': uploadTargetChunkSize,
        'uploadMaxChunkSize': uploadMaxChunkSize,
        'notifyNewData': notifyNewData,
        'notifyUploadSuccess': notifyUploadSuccess,
        'notifyManualSyncNeeded': notifyManualSyncNeeded,
        'notifyAppRestartedDev': notifyAppRestartedDev,
        'allowDemoData': allowDemoData,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        pushEnabled: json['pushEnabled'] as bool? ?? true,
        telegramFallback: json['telegramFallback'] as bool? ?? true,
        geofenceAlerts: json['geofenceAlerts'] as bool? ?? true,
        weeklyDigest: json['weeklyDigest'] as bool? ?? false,
        latestSyncMinutes: json['latestSyncMinutes'] as int? ?? 5,
        historySyncMinutes: json['historySyncMinutes'] as int? ?? 15,
        alertsInstantly: json['alertsInstantly'] as bool? ?? true,
        gpsIntervalMinutes: json['gpsIntervalMinutes'] as int? ?? 10,
        gpsAccuracyTargetM: json['gpsAccuracyTargetM'] as int? ?? 150,
        gpsRetryPoorAccuracyMinutes:
            json['gpsRetryPoorAccuracyMinutes'] as int? ?? 3,
        gpsMinDistanceM: json['gpsMinDistanceM'] as int? ?? 50,
        uploadEnabled: json['uploadEnabled'] as bool? ?? true,
        serverBaseUrl: json['serverBaseUrl'] as String? ?? '',
        serverIngestKey: json['serverIngestKey'] as String? ?? '',
        serverDeviceKey: json['serverDeviceKey'] as String? ?? '',
        serverStableDeviceKey: json['serverStableDeviceKey'] as String? ?? '',
        uploadIntervalMinutes: json['uploadIntervalMinutes'] as int? ?? 1,
        uploadMaxBatchAgeMinutes: json['uploadMaxBatchAgeMinutes'] as int? ?? 1,
        uploadTargetChunkSize: json['uploadTargetChunkSize'] as int? ?? 15,
        uploadMaxChunkSize: json['uploadMaxChunkSize'] as int? ?? 30,
        notifyNewData: json['notifyNewData'] as bool? ?? true,
        notifyUploadSuccess: json['notifyUploadSuccess'] as bool? ?? false,
        notifyManualSyncNeeded: json['notifyManualSyncNeeded'] as bool? ?? true,
        notifyAppRestartedDev: json['notifyAppRestartedDev'] as bool? ?? false,
        allowDemoData: json['allowDemoData'] as bool? ?? false,
      );
}

class AppPrefsState {
  const AppPrefsState({
    required this.controlForm,
    required this.trustForm,
    required this.settings,
  });

  final ControlForm controlForm;
  final TrustForm trustForm;
  final AppSettings settings;

  AppPrefsState copyWith({
    ControlForm? controlForm,
    TrustForm? trustForm,
    AppSettings? settings,
  }) {
    return AppPrefsState(
      controlForm: controlForm ?? this.controlForm,
      trustForm: trustForm ?? this.trustForm,
      settings: settings ?? this.settings,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'controlForm': controlForm.toJson(),
        'trustForm': trustForm.toJson(),
        'settings': settings.toJson(),
      };

  factory AppPrefsState.fromJson(Map<String, dynamic> json) => AppPrefsState(
        controlForm: ControlForm.fromJson(
          (json['controlForm'] as Map<dynamic, dynamic>? ??
                  <dynamic, dynamic>{})
              .cast<String, dynamic>(),
        ),
        trustForm: TrustForm.fromJson(
          (json['trustForm'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
              .cast<String, dynamic>(),
        ),
        settings: AppSettings.fromJson(
          (json['settings'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
              .cast<String, dynamic>(),
        ),
      );

  factory AppPrefsState.seed() => const AppPrefsState(
        controlForm: ControlForm(
          fullName: '',
          phone: '',
          watchModel: '',
          sourceType: 'vendor_sdk',
          emergencyContact: '',
          emergencyPhone: '',
          medicalNote: '',
        ),
        trustForm: TrustForm(
          fullName: '',
          relationType: '',
          channel: 'push',
          phone: '',
          email: '',
          canViewLocation: false,
          canReceiveAlerts: false,
          canCall: false,
        ),
        settings: AppSettings(
          pushEnabled: true,
          telegramFallback: true,
          geofenceAlerts: true,
          weeklyDigest: false,
          latestSyncMinutes: 5,
          historySyncMinutes: 15,
          alertsInstantly: true,
          gpsIntervalMinutes: 10,
          gpsAccuracyTargetM: 150,
          gpsRetryPoorAccuracyMinutes: 3,
          gpsMinDistanceM: 50,
          uploadEnabled: true,
          serverBaseUrl: '',
          serverIngestKey: '',
          serverDeviceKey: '',
          serverStableDeviceKey: '',
          uploadIntervalMinutes: 1,
          uploadMaxBatchAgeMinutes: 1,
          uploadTargetChunkSize: 15,
          uploadMaxChunkSize: 30,
          notifyNewData: true,
          notifyUploadSuccess: false,
          notifyManualSyncNeeded: true,
          notifyAppRestartedDev: false,
          allowDemoData: false,
        ),
      );
}

class DeviceGattCharacteristic {
  const DeviceGattCharacteristic({
    required this.uuid,
    required this.propertiesLabel,
  });

  final String uuid;
  final String propertiesLabel;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uuid': uuid,
        'propertiesLabel': propertiesLabel,
      };

  factory DeviceGattCharacteristic.fromJson(Map<String, dynamic> json) {
    return DeviceGattCharacteristic(
      uuid: json['uuid'] as String? ?? '',
      propertiesLabel: json['propertiesLabel'] as String? ?? '',
    );
  }
}

class DeviceGattService {
  const DeviceGattService({
    required this.uuid,
    required this.isPrimary,
    required this.characteristics,
  });

  final String uuid;
  final bool isPrimary;
  final List<DeviceGattCharacteristic> characteristics;

  int get characteristicCount => characteristics.length;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uuid': uuid,
        'isPrimary': isPrimary,
        'characteristics': characteristics
            .map((item) => item.toJson())
            .toList(growable: false),
      };

  factory DeviceGattService.fromJson(Map<String, dynamic> json) {
    return DeviceGattService(
      uuid: json['uuid'] as String? ?? '',
      isPrimary: json['isPrimary'] as bool? ?? true,
      characteristics:
          ((json['characteristics'] as List<dynamic>? ?? const <dynamic>[]).map(
        (item) => DeviceGattCharacteristic.fromJson(
          (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
        ),
      )).toList(growable: false),
    );
  }
}

class DeviceBinding {
  const DeviceBinding({
    required this.deviceId,
    required this.adapterId,
    required this.adapterLabel,
    required this.layerLabel,
    required this.watchModel,
    required this.firmwareVersion,
    required this.isConnected,
    required this.batteryPct,
    required this.statusText,
    required this.platform,
    required this.companionApp,
    required this.bluetoothName,
    required this.addedAtIso,
    required this.lastSyncAtIso,
    required this.isTestDevice,
    this.lastBleSessionAtIso,
    this.gattServices = const <DeviceGattService>[],
  });

  final String deviceId;
  final String adapterId;
  final String adapterLabel;
  final String layerLabel;
  final String watchModel;
  final String firmwareVersion;
  final bool isConnected;
  final int batteryPct;
  final String statusText;
  final String platform;
  final String companionApp;
  final String bluetoothName;
  final String addedAtIso;
  final String? lastSyncAtIso;
  final bool isTestDevice;
  final String? lastBleSessionAtIso;
  final List<DeviceGattService> gattServices;

  int get gattServiceCount => gattServices.length;
  int get gattCharacteristicCount =>
      gattServices.fold<int>(0, (sum, item) => sum + item.characteristicCount);
  bool get hasGattInventory => gattServices.isNotEmpty;

  DeviceBinding copyWith({
    String? deviceId,
    String? adapterId,
    String? adapterLabel,
    String? layerLabel,
    String? watchModel,
    String? firmwareVersion,
    bool? isConnected,
    int? batteryPct,
    String? statusText,
    String? platform,
    String? companionApp,
    String? bluetoothName,
    String? addedAtIso,
    String? lastSyncAtIso,
    bool? isTestDevice,
    String? lastBleSessionAtIso,
    List<DeviceGattService>? gattServices,
  }) {
    return DeviceBinding(
      deviceId: deviceId ?? this.deviceId,
      adapterId: adapterId ?? this.adapterId,
      adapterLabel: adapterLabel ?? this.adapterLabel,
      layerLabel: layerLabel ?? this.layerLabel,
      watchModel: watchModel ?? this.watchModel,
      firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      isConnected: isConnected ?? this.isConnected,
      batteryPct: batteryPct ?? this.batteryPct,
      statusText: statusText ?? this.statusText,
      platform: platform ?? this.platform,
      companionApp: companionApp ?? this.companionApp,
      bluetoothName: bluetoothName ?? this.bluetoothName,
      addedAtIso: addedAtIso ?? this.addedAtIso,
      lastSyncAtIso: lastSyncAtIso ?? this.lastSyncAtIso,
      isTestDevice: isTestDevice ?? this.isTestDevice,
      lastBleSessionAtIso: lastBleSessionAtIso ?? this.lastBleSessionAtIso,
      gattServices: gattServices ?? this.gattServices,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'deviceId': deviceId,
        'adapterId': adapterId,
        'adapterLabel': adapterLabel,
        'layerLabel': layerLabel,
        'watchModel': watchModel,
        'firmwareVersion': firmwareVersion,
        'isConnected': isConnected,
        'batteryPct': batteryPct,
        'statusText': statusText,
        'platform': platform,
        'companionApp': companionApp,
        'bluetoothName': bluetoothName,
        'addedAtIso': addedAtIso,
        'lastSyncAtIso': lastSyncAtIso,
        'isTestDevice': isTestDevice,
        'lastBleSessionAtIso': lastBleSessionAtIso,
        'gattServices':
            gattServices.map((item) => item.toJson()).toList(growable: false),
      };

  factory DeviceBinding.fromJson(Map<String, dynamic> json) => DeviceBinding(
        deviceId: json['deviceId'] as String? ?? '',
        adapterId: json['adapterId'] as String? ?? '',
        adapterLabel: json['adapterLabel'] as String? ?? '',
        layerLabel: json['layerLabel'] as String? ?? '',
        watchModel: json['watchModel'] as String? ?? '',
        firmwareVersion: json['firmwareVersion'] as String? ?? '',
        isConnected: json['isConnected'] as bool? ?? false,
        batteryPct: json['batteryPct'] as int? ?? 0,
        statusText: json['statusText'] as String? ?? '',
        platform: json['platform'] as String? ?? '',
        companionApp: json['companionApp'] as String? ?? '',
        bluetoothName: json['bluetoothName'] as String? ?? '',
        addedAtIso: json['addedAtIso'] as String? ?? '',
        lastSyncAtIso: json['lastSyncAtIso'] as String?,
        isTestDevice: json['isTestDevice'] as bool? ?? false,
        lastBleSessionAtIso: json['lastBleSessionAtIso'] as String?,
        gattServices:
            ((json['gattServices'] as List<dynamic>? ?? const <dynamic>[]).map(
          (item) => DeviceGattService.fromJson(
            (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
          ),
        )).toList(growable: false),
      );
}

class DeviceRuntimeState {
  const DeviceRuntimeState({
    required this.selectedAdapterId,
    required this.activeDeviceId,
    required this.permissionGrants,
    required this.connectedDevices,
    required this.deviceBinding,
  });

  final String selectedAdapterId;
  final String? activeDeviceId;
  final Map<String, bool> permissionGrants;
  final List<DeviceBinding> connectedDevices;
  final DeviceBinding? deviceBinding;

  DeviceRuntimeState copyWith({
    String? selectedAdapterId,
    String? activeDeviceId,
    Map<String, bool>? permissionGrants,
    List<DeviceBinding>? connectedDevices,
    DeviceBinding? deviceBinding,
    bool clearDeviceBinding = false,
    bool clearActiveDevice = false,
  }) {
    return DeviceRuntimeState(
      selectedAdapterId: selectedAdapterId ?? this.selectedAdapterId,
      activeDeviceId:
          clearActiveDevice ? null : activeDeviceId ?? this.activeDeviceId,
      permissionGrants: permissionGrants ?? this.permissionGrants,
      connectedDevices: connectedDevices ?? this.connectedDevices,
      deviceBinding:
          clearDeviceBinding ? null : deviceBinding ?? this.deviceBinding,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'selectedAdapterId': selectedAdapterId,
        'activeDeviceId': activeDeviceId,
        'permissionGrants': permissionGrants,
        'connectedDevices':
            connectedDevices.map((item) => item.toJson()).toList(),
        'deviceBinding': deviceBinding?.toJson(),
      };

  factory DeviceRuntimeState.fromJson(Map<String, dynamic> json) => (() {
        final binding = json['deviceBinding'] == null
            ? null
            : DeviceBinding.fromJson(
                (json['deviceBinding'] as Map<dynamic, dynamic>)
                    .cast<String, dynamic>(),
              );
        final connected =
            ((json['connectedDevices'] as List<dynamic>? ?? <dynamic>[]).map(
          (item) => DeviceBinding.fromJson(
            (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
          ),
        )).toList();
        final fallbackConnected = connected.isEmpty && binding != null
            ? <DeviceBinding>[binding]
            : connected;

        return DeviceRuntimeState(
          selectedAdapterId:
              json['selectedAdapterId'] as String? ?? 'vendor_sdk',
          activeDeviceId:
              json['activeDeviceId'] as String? ?? binding?.deviceId,
          permissionGrants: ((json['permissionGrants']
                      as Map<dynamic, dynamic>? ??
                  <dynamic, dynamic>{})
              .map((key, value) => MapEntry(key.toString(), value == true))),
          connectedDevices: fallbackConnected,
          deviceBinding: binding,
        );
      })();

  factory DeviceRuntimeState.empty() => const DeviceRuntimeState(
        selectedAdapterId: 'vendor_sdk',
        activeDeviceId: null,
        permissionGrants: <String, bool>{},
        connectedDevices: <DeviceBinding>[],
        deviceBinding: null,
      );
}
