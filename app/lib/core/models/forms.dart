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
    required this.latestSyncSeconds,
    required this.alertsInstantly,
    required this.gpsEnabled,
    required this.gpsIntervalSeconds,
    required this.gpsAccuracyTargetM,
    required this.gpsRetryPoorAccuracySeconds,
    required this.gpsMinDistanceM,
    required this.healthConnectEnabled,
    required this.bleEnabled,
    required this.uploadEnabled,
    required this.serverBaseUrl,
    required this.serverIngestKey,
    required this.serverDeviceKey,
    required this.serverStableDeviceKey,
    required this.uploadIntervalSeconds,
    required this.uploadMaxChunkSize,
    required this.appUpdateEnabled,
    required this.appUpdateMetadataUrl,
    required this.appUpdateCheckIntervalSeconds,
    required this.appUpdateAutoDownload,
    required this.appUpdateAutoInstall,
    required this.notifyNewData,
    required this.notifyUploadSuccess,
    required this.notifyManualSyncNeeded,
    required this.notifyAppRestartedDev,
    required this.notifyAppUpdateAvailable,
    required this.notifyAppUpdateProgress,
  });

  final bool pushEnabled;
  final bool telegramFallback;
  final bool geofenceAlerts;
  final bool weeklyDigest;
  final int latestSyncSeconds;
  final bool alertsInstantly;
  final bool gpsEnabled;
  final int gpsIntervalSeconds;
  final int gpsAccuracyTargetM;
  final int gpsRetryPoorAccuracySeconds;
  final int gpsMinDistanceM;
  final bool healthConnectEnabled;
  final bool bleEnabled;
  final bool uploadEnabled;
  final String serverBaseUrl;
  final String serverIngestKey;
  final String serverDeviceKey;
  final String serverStableDeviceKey;
  final int uploadIntervalSeconds;
  final int uploadMaxChunkSize;
  final bool appUpdateEnabled;
  final String appUpdateMetadataUrl;
  final int appUpdateCheckIntervalSeconds;
  final bool appUpdateAutoDownload;
  final bool appUpdateAutoInstall;
  final bool notifyNewData;
  final bool notifyUploadSuccess;
  final bool notifyManualSyncNeeded;
  final bool notifyAppRestartedDev;
  final bool notifyAppUpdateAvailable;
  final bool notifyAppUpdateProgress;

  AppSettings copyWith({
    bool? pushEnabled,
    bool? telegramFallback,
    bool? geofenceAlerts,
    bool? weeklyDigest,
    int? latestSyncSeconds,
    bool? alertsInstantly,
    bool? gpsEnabled,
    int? gpsIntervalSeconds,
    int? gpsAccuracyTargetM,
    int? gpsRetryPoorAccuracySeconds,
    int? gpsMinDistanceM,
    bool? healthConnectEnabled,
    bool? bleEnabled,
    bool? uploadEnabled,
    String? serverBaseUrl,
    String? serverIngestKey,
    String? serverDeviceKey,
    String? serverStableDeviceKey,
    int? uploadIntervalSeconds,
    int? uploadMaxChunkSize,
    bool? appUpdateEnabled,
    String? appUpdateMetadataUrl,
    int? appUpdateCheckIntervalSeconds,
    bool? appUpdateAutoDownload,
    bool? appUpdateAutoInstall,
    bool? notifyNewData,
    bool? notifyUploadSuccess,
    bool? notifyManualSyncNeeded,
    bool? notifyAppRestartedDev,
    bool? notifyAppUpdateAvailable,
    bool? notifyAppUpdateProgress,
  }) {
    return AppSettings(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      telegramFallback: telegramFallback ?? this.telegramFallback,
      geofenceAlerts: geofenceAlerts ?? this.geofenceAlerts,
      weeklyDigest: weeklyDigest ?? this.weeklyDigest,
      latestSyncSeconds: latestSyncSeconds ?? this.latestSyncSeconds,
      alertsInstantly: alertsInstantly ?? this.alertsInstantly,
      gpsEnabled: gpsEnabled ?? this.gpsEnabled,
      gpsIntervalSeconds: gpsIntervalSeconds ?? this.gpsIntervalSeconds,
      gpsAccuracyTargetM: gpsAccuracyTargetM ?? this.gpsAccuracyTargetM,
      gpsRetryPoorAccuracySeconds:
          gpsRetryPoorAccuracySeconds ?? this.gpsRetryPoorAccuracySeconds,
      gpsMinDistanceM: gpsMinDistanceM ?? this.gpsMinDistanceM,
      healthConnectEnabled: healthConnectEnabled ?? this.healthConnectEnabled,
      bleEnabled: bleEnabled ?? this.bleEnabled,
      uploadEnabled: uploadEnabled ?? this.uploadEnabled,
      serverBaseUrl: serverBaseUrl ?? this.serverBaseUrl,
      serverIngestKey: serverIngestKey ?? this.serverIngestKey,
      serverDeviceKey: serverDeviceKey ?? this.serverDeviceKey,
      serverStableDeviceKey:
          serverStableDeviceKey ?? this.serverStableDeviceKey,
      uploadIntervalSeconds:
          uploadIntervalSeconds ?? this.uploadIntervalSeconds,
      uploadMaxChunkSize: uploadMaxChunkSize ?? this.uploadMaxChunkSize,
      appUpdateEnabled: appUpdateEnabled ?? this.appUpdateEnabled,
      appUpdateMetadataUrl: appUpdateMetadataUrl ?? this.appUpdateMetadataUrl,
      appUpdateCheckIntervalSeconds:
          appUpdateCheckIntervalSeconds ?? this.appUpdateCheckIntervalSeconds,
      appUpdateAutoDownload:
          appUpdateAutoDownload ?? this.appUpdateAutoDownload,
      appUpdateAutoInstall: appUpdateAutoInstall ?? this.appUpdateAutoInstall,
      notifyNewData: notifyNewData ?? this.notifyNewData,
      notifyUploadSuccess: notifyUploadSuccess ?? this.notifyUploadSuccess,
      notifyManualSyncNeeded:
          notifyManualSyncNeeded ?? this.notifyManualSyncNeeded,
      notifyAppRestartedDev:
          notifyAppRestartedDev ?? this.notifyAppRestartedDev,
      notifyAppUpdateAvailable:
          notifyAppUpdateAvailable ?? this.notifyAppUpdateAvailable,
      notifyAppUpdateProgress:
          notifyAppUpdateProgress ?? this.notifyAppUpdateProgress,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'pushEnabled': pushEnabled,
        'telegramFallback': telegramFallback,
        'geofenceAlerts': geofenceAlerts,
        'weeklyDigest': weeklyDigest,
        'latestSyncSeconds': latestSyncSeconds,
        'alertsInstantly': alertsInstantly,
        'gpsEnabled': gpsEnabled,
        'gpsIntervalSeconds': gpsIntervalSeconds,
        'gpsAccuracyTargetM': gpsAccuracyTargetM,
        'gpsRetryPoorAccuracySeconds': gpsRetryPoorAccuracySeconds,
        'gpsMinDistanceM': gpsMinDistanceM,
        'healthConnectEnabled': healthConnectEnabled,
        'bleEnabled': bleEnabled,
        'uploadEnabled': uploadEnabled,
        'serverBaseUrl': serverBaseUrl,
        'serverIngestKey': serverIngestKey,
        'serverDeviceKey': serverDeviceKey,
        'serverStableDeviceKey': serverStableDeviceKey,
        'uploadIntervalSeconds': uploadIntervalSeconds,
        'uploadMaxChunkSize': uploadMaxChunkSize,
        'appUpdateEnabled': appUpdateEnabled,
        'appUpdateMetadataUrl': appUpdateMetadataUrl,
        'appUpdateCheckIntervalSeconds': appUpdateCheckIntervalSeconds,
        'appUpdateAutoDownload': appUpdateAutoDownload,
        'appUpdateAutoInstall': appUpdateAutoInstall,
        'notifyNewData': notifyNewData,
        'notifyUploadSuccess': notifyUploadSuccess,
        'notifyManualSyncNeeded': notifyManualSyncNeeded,
        'notifyAppRestartedDev': notifyAppRestartedDev,
        'notifyAppUpdateAvailable': notifyAppUpdateAvailable,
        'notifyAppUpdateProgress': notifyAppUpdateProgress,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        pushEnabled: json['pushEnabled'] as bool? ?? true,
        telegramFallback: json['telegramFallback'] as bool? ?? true,
        geofenceAlerts: json['geofenceAlerts'] as bool? ?? true,
        weeklyDigest: json['weeklyDigest'] as bool? ?? false,
        latestSyncSeconds: _readSeconds(
          json,
          secondsKey: 'latestSyncSeconds',
          legacyMinutesKey: 'latestSyncMinutes',
          fallbackSeconds: 60,
          legacyDefaultMinutes: 5,
        ),
        alertsInstantly: json['alertsInstantly'] as bool? ?? true,
        gpsEnabled: json['gpsEnabled'] as bool? ?? true,
        gpsIntervalSeconds: _readSeconds(
          json,
          secondsKey: 'gpsIntervalSeconds',
          legacyMinutesKey: 'gpsIntervalMinutes',
          fallbackSeconds: 60,
          legacyDefaultMinutes: 10,
        ),
        gpsAccuracyTargetM: _readInt(json, 'gpsAccuracyTargetM', 150),
        gpsRetryPoorAccuracySeconds: _readSeconds(
          json,
          secondsKey: 'gpsRetryPoorAccuracySeconds',
          legacyMinutesKey: 'gpsRetryPoorAccuracyMinutes',
          fallbackSeconds: 30,
          legacyDefaultMinutes: 3,
        ),
        gpsMinDistanceM: _readInt(json, 'gpsMinDistanceM', 50),
        healthConnectEnabled: json['healthConnectEnabled'] as bool? ?? true,
        bleEnabled: json['bleEnabled'] as bool? ?? true,
        uploadEnabled: json['uploadEnabled'] as bool? ?? true,
        serverBaseUrl: json['serverBaseUrl'] as String? ?? '',
        serverIngestKey: json['serverIngestKey'] as String? ?? '',
        serverDeviceKey: json['serverDeviceKey'] as String? ?? '',
        serverStableDeviceKey: json['serverStableDeviceKey'] as String? ?? '',
        uploadIntervalSeconds: _readSeconds(
          json,
          secondsKey: 'uploadIntervalSeconds',
          legacyMinutesKey: 'uploadIntervalMinutes',
          fallbackSeconds: 30,
          legacyDefaultMinutes: 1,
        ),
        uploadMaxChunkSize: _readInt(json, 'uploadMaxChunkSize', 30),
        appUpdateEnabled: json['appUpdateEnabled'] as bool? ?? true,
        appUpdateMetadataUrl: json['appUpdateMetadataUrl'] as String? ?? '',
        appUpdateCheckIntervalSeconds: _readSeconds(
          json,
          secondsKey: 'appUpdateCheckIntervalSeconds',
          legacyMinutesKey: 'appUpdateCheckIntervalMinutes',
          fallbackSeconds: 60,
          legacyDefaultMinutes: 5,
        ),
        appUpdateAutoDownload: json['appUpdateAutoDownload'] as bool? ?? true,
        appUpdateAutoInstall: json['appUpdateAutoInstall'] as bool? ?? true,
        notifyNewData: json['notifyNewData'] as bool? ?? true,
        notifyUploadSuccess: json['notifyUploadSuccess'] as bool? ?? false,
        notifyManualSyncNeeded: json['notifyManualSyncNeeded'] as bool? ?? true,
        notifyAppRestartedDev: json['notifyAppRestartedDev'] as bool? ?? false,
        notifyAppUpdateAvailable:
            json['notifyAppUpdateAvailable'] as bool? ?? true,
        notifyAppUpdateProgress:
            json['notifyAppUpdateProgress'] as bool? ?? true,
      );

  static int _readInt(
    Map<String, dynamic> json,
    String key,
    int fallback,
  ) {
    final value = json[key];
    if (value is int) {
      return value;
    }
    if (value is num) {
      return value.round();
    }
    return fallback;
  }

  static int _readSeconds(
    Map<String, dynamic> json, {
    required String secondsKey,
    required String legacyMinutesKey,
    required int fallbackSeconds,
    required int legacyDefaultMinutes,
  }) {
    final seconds = json[secondsKey];
    if (seconds is int) {
      return seconds;
    }
    if (seconds is num) {
      return seconds.round();
    }

    final legacyMinutes = json[legacyMinutesKey];
    if (legacyMinutes is int) {
      return legacyMinutes == legacyDefaultMinutes
          ? fallbackSeconds
          : legacyMinutes * 60;
    }
    if (legacyMinutes is num) {
      final rounded = legacyMinutes.round();
      return rounded == legacyDefaultMinutes
          ? fallbackSeconds
          : (legacyMinutes * 60).round();
    }

    return fallbackSeconds;
  }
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
          latestSyncSeconds: 60,
          alertsInstantly: true,
          gpsEnabled: true,
          gpsIntervalSeconds: 60,
          gpsAccuracyTargetM: 150,
          gpsRetryPoorAccuracySeconds: 30,
          gpsMinDistanceM: 50,
          healthConnectEnabled: true,
          bleEnabled: true,
          uploadEnabled: true,
          serverBaseUrl: '',
          serverIngestKey: '',
          serverDeviceKey: '',
          serverStableDeviceKey: '',
          uploadIntervalSeconds: 30,
          uploadMaxChunkSize: 30,
          appUpdateEnabled: true,
          appUpdateMetadataUrl: '',
          appUpdateCheckIntervalSeconds: 60,
          appUpdateAutoDownload: true,
          appUpdateAutoInstall: true,
          notifyNewData: true,
          notifyUploadSuccess: false,
          notifyManualSyncNeeded: true,
          notifyAppRestartedDev: false,
          notifyAppUpdateAvailable: true,
          notifyAppUpdateProgress: true,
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
        final loadedBinding = json['deviceBinding'] == null
            ? null
            : DeviceBinding.fromJson(
                (json['deviceBinding'] as Map<dynamic, dynamic>)
                    .cast<String, dynamic>(),
              );
        final binding =
            loadedBinding?.isTestDevice == true ? null : loadedBinding;
        final connected =
            ((json['connectedDevices'] as List<dynamic>? ?? <dynamic>[]).map(
          (item) => DeviceBinding.fromJson(
            (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
          ),
        )).where((item) => !item.isTestDevice).toList();
        final fallbackConnected = connected.isEmpty && binding != null
            ? <DeviceBinding>[binding]
            : connected;
        final requestedActiveId = json['activeDeviceId'] as String?;
        final activeDeviceId = fallbackConnected.any(
          (item) => item.deviceId == requestedActiveId,
        )
            ? requestedActiveId
            : binding?.deviceId ??
                (fallbackConnected.isEmpty
                    ? null
                    : fallbackConnected.first.deviceId);

        return DeviceRuntimeState(
          selectedAdapterId:
              json['selectedAdapterId'] as String? ?? 'vendor_sdk',
          activeDeviceId: activeDeviceId,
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
