enum AlertState { newAlert, acked }

enum AlertSeverity { warn, critical }

String resolveCanonicalWardId({
  required String selectedWardId,
  String? activeDeviceId,
}) {
  final selected = selectedWardId.trim();
  if (selected.isNotEmpty) {
    return selected;
  }
  final deviceId = activeDeviceId?.trim() ?? '';
  if (deviceId.isNotEmpty) {
    return 'ward-$deviceId';
  }
  return 'ward-local';
}

class WardAlert {
  const WardAlert({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.status,
    required this.triggeredAt,
  });

  final String id;
  final String title;
  final String message;
  final AlertSeverity severity;
  final AlertState status;
  final String triggeredAt;

  WardAlert copyWith({
    String? id,
    String? title,
    String? message,
    AlertSeverity? severity,
    AlertState? status,
    String? triggeredAt,
  }) {
    return WardAlert(
      id: id ?? this.id,
      title: title ?? this.title,
      message: message ?? this.message,
      severity: severity ?? this.severity,
      status: status ?? this.status,
      triggeredAt: triggeredAt ?? this.triggeredAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'title': title,
        'message': message,
        'severity': severity.name,
        'status': status.name,
        'triggeredAt': triggeredAt,
      };

  factory WardAlert.fromJson(Map<String, dynamic> json) => WardAlert(
        id: json['id'] as String? ?? '',
        title: json['title'] as String? ?? '',
        message: json['message'] as String? ?? '',
        severity: AlertSeverity.values
            .byName(json['severity'] as String? ?? AlertSeverity.warn.name),
        status: AlertState.values
            .byName(json['status'] as String? ?? AlertState.acked.name),
        triggeredAt: json['triggeredAt'] as String? ?? '',
      );
}

class WardPermissions {
  const WardPermissions({
    required this.vitals,
    required this.location,
    required this.alerts,
  });

  final bool vitals;
  final bool location;
  final bool alerts;

  WardPermissions copyWith({
    bool? vitals,
    bool? location,
    bool? alerts,
  }) {
    return WardPermissions(
      vitals: vitals ?? this.vitals,
      location: location ?? this.location,
      alerts: alerts ?? this.alerts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'vitals': vitals,
        'location': location,
        'alerts': alerts,
      };

  factory WardPermissions.fromJson(Map<String, dynamic> json) =>
      WardPermissions(
        vitals: json['vitals'] as bool? ?? true,
        location: json['location'] as bool? ?? true,
        alerts: json['alerts'] as bool? ?? true,
      );
}

class Ward {
  const Ward({
    required this.id,
    required this.name,
    required this.age,
    required this.relation,
    required this.locationLabel,
    required this.locationAge,
    required this.online,
    required this.lastPulse,
    required this.spo2,
    required this.batteryPct,
    required this.syncAge,
    required this.note,
    required this.diagnosis,
    required this.medicines,
    required this.allergies,
    required this.doctor,
    required this.doctorPhone,
    required this.emergencyNote,
    required this.permissions,
    required this.pulseHistory,
    required this.alerts,
  });

  final String id;
  final String name;
  final int age;
  final String relation;
  final String locationLabel;
  final String locationAge;
  final bool online;
  final int lastPulse;
  final int spo2;
  final int batteryPct;
  final String syncAge;
  final String note;
  final String diagnosis;
  final String medicines;
  final String allergies;
  final String doctor;
  final String doctorPhone;
  final String emergencyNote;
  final WardPermissions permissions;
  final List<int> pulseHistory;
  final List<WardAlert> alerts;

  factory Ward.placeholder() => const Ward(
        id: '',
        name: 'Данные ещё не получены',
        age: 0,
        relation: '',
        locationLabel: 'Нет координат',
        locationAge: 'Нет данных',
        online: false,
        lastPulse: 0,
        spo2: 0,
        batteryPct: 0,
        syncAge: 'Нет данных',
        note: 'Добавьте часы, выдайте разрешения и дождитесь первого локального sync.',
        diagnosis: '',
        medicines: '',
        allergies: '',
        doctor: '',
        doctorPhone: '',
        emergencyNote: '',
        permissions: WardPermissions(
          vitals: false,
          location: false,
          alerts: false,
        ),
        pulseHistory: <int>[],
        alerts: <WardAlert>[],
      );

  Ward copyWith({
    String? id,
    String? name,
    int? age,
    String? relation,
    String? locationLabel,
    String? locationAge,
    bool? online,
    int? lastPulse,
    int? spo2,
    int? batteryPct,
    String? syncAge,
    String? note,
    String? diagnosis,
    String? medicines,
    String? allergies,
    String? doctor,
    String? doctorPhone,
    String? emergencyNote,
    WardPermissions? permissions,
    List<int>? pulseHistory,
    List<WardAlert>? alerts,
  }) {
    return Ward(
      id: id ?? this.id,
      name: name ?? this.name,
      age: age ?? this.age,
      relation: relation ?? this.relation,
      locationLabel: locationLabel ?? this.locationLabel,
      locationAge: locationAge ?? this.locationAge,
      online: online ?? this.online,
      lastPulse: lastPulse ?? this.lastPulse,
      spo2: spo2 ?? this.spo2,
      batteryPct: batteryPct ?? this.batteryPct,
      syncAge: syncAge ?? this.syncAge,
      note: note ?? this.note,
      diagnosis: diagnosis ?? this.diagnosis,
      medicines: medicines ?? this.medicines,
      allergies: allergies ?? this.allergies,
      doctor: doctor ?? this.doctor,
      doctorPhone: doctorPhone ?? this.doctorPhone,
      emergencyNote: emergencyNote ?? this.emergencyNote,
      permissions: permissions ?? this.permissions,
      pulseHistory: pulseHistory ?? this.pulseHistory,
      alerts: alerts ?? this.alerts,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'name': name,
        'age': age,
        'relation': relation,
        'locationLabel': locationLabel,
        'locationAge': locationAge,
        'online': online,
        'lastPulse': lastPulse,
        'spo2': spo2,
        'batteryPct': batteryPct,
        'syncAge': syncAge,
        'note': note,
        'diagnosis': diagnosis,
        'medicines': medicines,
        'allergies': allergies,
        'doctor': doctor,
        'doctorPhone': doctorPhone,
        'emergencyNote': emergencyNote,
        'permissions': permissions.toJson(),
        'pulseHistory': pulseHistory,
        'alerts': alerts.map((item) => item.toJson()).toList(),
      };

  factory Ward.fromJson(Map<String, dynamic> json) => Ward(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        age: json['age'] as int? ?? 0,
        relation: json['relation'] as String? ?? '',
        locationLabel: json['locationLabel'] as String? ?? '',
        locationAge: json['locationAge'] as String? ?? '',
        online: json['online'] as bool? ?? false,
        lastPulse: json['lastPulse'] as int? ?? 0,
        spo2: json['spo2'] as int? ?? 0,
        batteryPct: json['batteryPct'] as int? ?? 0,
        syncAge: json['syncAge'] as String? ?? '',
        note: json['note'] as String? ?? '',
        diagnosis: json['diagnosis'] as String? ?? '',
        medicines: json['medicines'] as String? ?? '',
        allergies: json['allergies'] as String? ?? '',
        doctor: json['doctor'] as String? ?? '',
        doctorPhone: json['doctorPhone'] as String? ?? '',
        emergencyNote: json['emergencyNote'] as String? ?? '',
        permissions: WardPermissions.fromJson(
            (json['permissions'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .cast<String, dynamic>()),
        pulseHistory: ((json['pulseHistory'] as List<dynamic>? ?? <dynamic>[])
            .map((item) => item as int)).toList(),
        alerts: ((json['alerts'] as List<dynamic>? ?? <dynamic>[]).map((item) =>
                WardAlert.fromJson(
                    (item as Map<dynamic, dynamic>).cast<String, dynamic>())))
            .toList(),
      );
}

class UiSummaryState {
  const UiSummaryState({
    required this.wards,
    required this.selectedWardId,
  });

  final List<Ward> wards;
  final String selectedWardId;

  Ward get selectedWard {
    if (wards.isEmpty) {
      return Ward.placeholder();
    }
    return wards.firstWhere(
      (item) => item.id == selectedWardId,
      orElse: () => wards.first,
    );
  }

  UiSummaryState copyWith({
    List<Ward>? wards,
    String? selectedWardId,
  }) {
    return UiSummaryState(
      wards: wards ?? this.wards,
      selectedWardId: selectedWardId ?? this.selectedWardId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'wards': wards.map((item) => item.toJson()).toList(),
        'selectedWardId': selectedWardId,
      };

  factory UiSummaryState.fromJson(Map<String, dynamic> json) => UiSummaryState(
        wards: ((json['wards'] as List<dynamic>? ?? <dynamic>[]).map(
          (item) => Ward.fromJson(
            (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
          ),
        )).toList(),
        selectedWardId: json['selectedWardId'] as String? ?? '',
      );

  factory UiSummaryState.seed() => const UiSummaryState(
        wards: <Ward>[],
        selectedWardId: '',
      );
}
