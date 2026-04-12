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
  });

  final bool pushEnabled;
  final bool telegramFallback;
  final bool geofenceAlerts;
  final bool weeklyDigest;
  final int latestSyncMinutes;
  final int historySyncMinutes;
  final bool alertsInstantly;

  AppSettings copyWith({
    bool? pushEnabled,
    bool? telegramFallback,
    bool? geofenceAlerts,
    bool? weeklyDigest,
    int? latestSyncMinutes,
    int? historySyncMinutes,
    bool? alertsInstantly,
  }) {
    return AppSettings(
      pushEnabled: pushEnabled ?? this.pushEnabled,
      telegramFallback: telegramFallback ?? this.telegramFallback,
      geofenceAlerts: geofenceAlerts ?? this.geofenceAlerts,
      weeklyDigest: weeklyDigest ?? this.weeklyDigest,
      latestSyncMinutes: latestSyncMinutes ?? this.latestSyncMinutes,
      historySyncMinutes: historySyncMinutes ?? this.historySyncMinutes,
      alertsInstantly: alertsInstantly ?? this.alertsInstantly,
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
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        pushEnabled: json['pushEnabled'] as bool? ?? true,
        telegramFallback: json['telegramFallback'] as bool? ?? true,
        geofenceAlerts: json['geofenceAlerts'] as bool? ?? true,
        weeklyDigest: json['weeklyDigest'] as bool? ?? false,
        latestSyncMinutes: json['latestSyncMinutes'] as int? ?? 5,
        historySyncMinutes: json['historySyncMinutes'] as int? ?? 15,
        alertsInstantly: json['alertsInstantly'] as bool? ?? true,
      );
}

class DeviceBinding {
  const DeviceBinding({
    required this.adapterId,
    required this.adapterLabel,
    required this.layerLabel,
    required this.watchModel,
    required this.firmwareVersion,
    required this.isConnected,
    required this.batteryPct,
    required this.statusText,
  });

  final String adapterId;
  final String adapterLabel;
  final String layerLabel;
  final String watchModel;
  final String firmwareVersion;
  final bool isConnected;
  final int batteryPct;
  final String statusText;

  DeviceBinding copyWith({
    String? adapterId,
    String? adapterLabel,
    String? layerLabel,
    String? watchModel,
    String? firmwareVersion,
    bool? isConnected,
    int? batteryPct,
    String? statusText,
  }) {
    return DeviceBinding(
      adapterId: adapterId ?? this.adapterId,
      adapterLabel: adapterLabel ?? this.adapterLabel,
      layerLabel: layerLabel ?? this.layerLabel,
      watchModel: watchModel ?? this.watchModel,
      firmwareVersion: firmwareVersion ?? this.firmwareVersion,
      isConnected: isConnected ?? this.isConnected,
      batteryPct: batteryPct ?? this.batteryPct,
      statusText: statusText ?? this.statusText,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'adapterId': adapterId,
        'adapterLabel': adapterLabel,
        'layerLabel': layerLabel,
        'watchModel': watchModel,
        'firmwareVersion': firmwareVersion,
        'isConnected': isConnected,
        'batteryPct': batteryPct,
        'statusText': statusText,
      };

  factory DeviceBinding.fromJson(Map<String, dynamic> json) => DeviceBinding(
        adapterId: json['adapterId'] as String? ?? '',
        adapterLabel: json['adapterLabel'] as String? ?? '',
        layerLabel: json['layerLabel'] as String? ?? '',
        watchModel: json['watchModel'] as String? ?? '',
        firmwareVersion: json['firmwareVersion'] as String? ?? '',
        isConnected: json['isConnected'] as bool? ?? false,
        batteryPct: json['batteryPct'] as int? ?? 0,
        statusText: json['statusText'] as String? ?? '',
      );
}
