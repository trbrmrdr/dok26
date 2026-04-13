import 'forms.dart';
import 'ward.dart';

class AppSnapshot {
  const AppSnapshot({
    required this.controlForm,
    required this.trustForm,
    required this.settings,
    required this.wards,
    required this.selectedWardId,
    required this.selectedAdapterId,
    required this.selectedDebugWatchId,
    required this.permissionGrants,
    required this.deviceBinding,
  });

  final ControlForm controlForm;
  final TrustForm trustForm;
  final AppSettings settings;
  final List<Ward> wards;
  final String selectedWardId;
  final String selectedAdapterId;
  final String selectedDebugWatchId;
  final Map<String, bool> permissionGrants;
  final DeviceBinding? deviceBinding;

  Ward get selectedWard => wards.firstWhere((item) => item.id == selectedWardId,
      orElse: () => wards.first);

  AppSnapshot copyWith({
    ControlForm? controlForm,
    TrustForm? trustForm,
    AppSettings? settings,
    List<Ward>? wards,
    String? selectedWardId,
    String? selectedAdapterId,
    String? selectedDebugWatchId,
    Map<String, bool>? permissionGrants,
    DeviceBinding? deviceBinding,
    bool clearDeviceBinding = false,
  }) {
    return AppSnapshot(
      controlForm: controlForm ?? this.controlForm,
      trustForm: trustForm ?? this.trustForm,
      settings: settings ?? this.settings,
      wards: wards ?? this.wards,
      selectedWardId: selectedWardId ?? this.selectedWardId,
      selectedAdapterId: selectedAdapterId ?? this.selectedAdapterId,
      selectedDebugWatchId: selectedDebugWatchId ?? this.selectedDebugWatchId,
      permissionGrants: permissionGrants ?? this.permissionGrants,
      deviceBinding:
          clearDeviceBinding ? null : deviceBinding ?? this.deviceBinding,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'controlForm': controlForm.toJson(),
        'trustForm': trustForm.toJson(),
        'settings': settings.toJson(),
        'wards': wards.map((item) => item.toJson()).toList(),
        'selectedWardId': selectedWardId,
        'selectedAdapterId': selectedAdapterId,
        'selectedDebugWatchId': selectedDebugWatchId,
        'permissionGrants': permissionGrants,
        'deviceBinding': deviceBinding?.toJson(),
      };

  factory AppSnapshot.fromJson(Map<String, dynamic> json) => AppSnapshot(
        controlForm: ControlForm.fromJson(
            (json['controlForm'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .cast<String, dynamic>()),
        trustForm: TrustForm.fromJson(
            (json['trustForm'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .cast<String, dynamic>()),
        settings: AppSettings.fromJson(
            (json['settings'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
                .cast<String, dynamic>()),
        wards: ((json['wards'] as List<dynamic>? ?? <dynamic>[]).map((item) =>
                Ward.fromJson(
                    (item as Map<dynamic, dynamic>).cast<String, dynamic>())))
            .toList(),
        selectedWardId: json['selectedWardId'] as String? ?? 'ward-1',
        selectedAdapterId:
            json['selectedAdapterId'] as String? ?? 'health_layer',
        selectedDebugWatchId:
            json['selectedDebugWatchId'] as String? ?? 'haylou-rt-ls05s',
        permissionGrants:
            ((json['permissionGrants'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .map((key, value) => MapEntry(
                      key.toString(),
                      value == true,
                    ))),
        deviceBinding: json['deviceBinding'] == null
            ? null
            : DeviceBinding.fromJson(
                (json['deviceBinding'] as Map<dynamic, dynamic>)
                    .cast<String, dynamic>()),
      );

  factory AppSnapshot.seed() => const AppSnapshot(
        controlForm: ControlForm(
          fullName: 'Иванов Иван Иванович',
          phone: '+7 999 123-45-67',
          watchModel: 'HAYLOU RT / LS05s',
          sourceType: 'health_layer',
          emergencyContact: 'Марина Иванова',
          emergencyPhone: '+7 999 765-43-21',
          medicalNote:
              'При тревоге отправлять pulse, battery и последнюю точку на сервер.',
        ),
        trustForm: TrustForm(
          fullName: 'Марина Иванова',
          relationType: 'parent',
          channel: 'push_telegram',
          phone: '+7 999 765-43-21',
          email: 'marina@example.com',
          canViewLocation: true,
          canReceiveAlerts: true,
          canCall: true,
        ),
        settings: AppSettings(
          pushEnabled: true,
          telegramFallback: true,
          geofenceAlerts: true,
          weeklyDigest: false,
          latestSyncMinutes: 5,
          historySyncMinutes: 15,
          alertsInstantly: true,
        ),
        wards: <Ward>[
          Ward(
            id: 'ward-1',
            name: 'Иванов Иван Иванович',
            age: 14,
            relation: 'сын',
            locationLabel: 'Проспект Мира, 12',
            locationAge: '2 мин назад',
            online: true,
            lastPulse: 78,
            spo2: 97,
            batteryPct: 62,
            syncAge: '12 сек назад',
            note: 'Маршрут стабилен, тревог нет',
            diagnosis: 'Наблюдение после синкопальных эпизодов',
            medicines: 'Магний по схеме, контроль после нагрузки',
            allergies: 'Не указаны',
            doctor: 'Доктор Смирнов',
            doctorPhone: '+7 999 111-22-33',
            emergencyNote: 'При тревоге сначала звонок родителю, затем врачу.',
            permissions:
                WardPermissions(vitals: true, location: true, alerts: true),
            pulseHistory: <int>[74, 76, 79, 81, 78, 80, 78],
            alerts: <WardAlert>[
              WardAlert(
                id: 'alert-1',
                title: 'Ночной выход из геозоны',
                message: 'Маршрут отклонился от привычного на 600 метров.',
                severity: AlertSeverity.warn,
                status: AlertState.acked,
                triggeredAt: 'вчера · 23:18',
              ),
            ],
          ),
          Ward(
            id: 'ward-2',
            name: 'Максимов Максим Максимович',
            age: 67,
            relation: 'подопечный',
            locationLabel: 'Парк Горького',
            locationAge: '5 мин назад',
            online: true,
            lastPulse: 84,
            spo2: 95,
            batteryPct: 54,
            syncAge: '1 мин назад',
            note: 'Ночная прогулка, геозона активна',
            diagnosis: 'Контроль пульса при длительных прогулках',
            medicines: 'Бета-блокатор утром',
            allergies: 'Пенициллин',
            doctor: 'Кардиолог Кузнецов',
            doctorPhone: '+7 999 444-55-66',
            emergencyNote:
                'Если pulse > 110 дольше 7 минут, создавать critical alert.',
            permissions:
                WardPermissions(vitals: true, location: true, alerts: true),
            pulseHistory: <int>[82, 83, 85, 84, 82, 83, 84],
            alerts: <WardAlert>[],
          ),
          Ward(
            id: 'ward-3',
            name: 'Петров Петр Петрович',
            age: 72,
            relation: 'пациент',
            locationLabel: 'Нет свежих координат',
            locationAge: '14 мин назад',
            online: false,
            lastPulse: 73,
            spo2: 96,
            batteryPct: 18,
            syncAge: '14 мин назад',
            note: 'Нужна проверка устройства',
            diagnosis: 'Контроль после выписки',
            medicines: 'Терапия по назначению врача',
            allergies: 'Не указаны',
            doctor: 'Доктор Астахова',
            doctorPhone: '+7 999 777-88-99',
            emergencyNote:
                'Если устройство offline > 15 минут, уведомлять опекуна.',
            permissions:
                WardPermissions(vitals: true, location: false, alerts: true),
            pulseHistory: <int>[72, 73, 74, 73, 72, 74, 73],
            alerts: <WardAlert>[
              WardAlert(
                id: 'alert-2',
                title: 'Устройство offline',
                message: 'Последняя синхронизация была более 10 минут назад.',
                severity: AlertSeverity.warn,
                status: AlertState.newAlert,
                triggeredAt: 'сегодня · 09:14',
              ),
            ],
          ),
        ],
        selectedWardId: 'ward-1',
        selectedAdapterId: 'health_layer',
        selectedDebugWatchId: 'haylou-rt-ls05s',
        permissionGrants: <String, bool>{
          'android.notifications': false,
          'android.bluetooth': true,
          'android.location': true,
          'android.health_connect': false,
          'android.activity': false,
          'android.background_location': false,
          'ios.notifications': false,
          'ios.bluetooth': false,
          'ios.healthkit': false,
          'ios.background_refresh': false,
          'ios.location_always': false,
          'ios.mi_fitness_health_sync': false,
        },
        deviceBinding: null,
      );
}
