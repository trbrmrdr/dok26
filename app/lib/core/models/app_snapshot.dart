import 'forms.dart';
import 'ward.dart';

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
      activeDeviceId: clearActiveDevice ? null : activeDeviceId ?? this.activeDeviceId,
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
        'connectedDevices': connectedDevices.map((item) => item.toJson()).toList(),
        'deviceBinding': deviceBinding?.toJson(),
      };

  factory DeviceRuntimeState.fromJson(Map<String, dynamic> json) =>
      (() {
        final binding = json['deviceBinding'] == null
            ? null
            : DeviceBinding.fromJson(
                (json['deviceBinding'] as Map<dynamic, dynamic>)
                    .cast<String, dynamic>(),
              );
        final connected = ((json['connectedDevices'] as List<dynamic>? ??
                <dynamic>[])
            .map(
              (item) => DeviceBinding.fromJson(
                (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
              ),
            ))
            .toList();
        final fallbackConnected = connected.isEmpty && binding != null
            ? <DeviceBinding>[binding]
            : connected;

        return DeviceRuntimeState(
          selectedAdapterId:
              json['selectedAdapterId'] as String? ?? 'health_layer',
          activeDeviceId: json['activeDeviceId'] as String? ?? binding?.deviceId,
          permissionGrants:
              ((json['permissionGrants'] as Map<dynamic, dynamic>? ??
                      <dynamic, dynamic>{})
                  .map((key, value) => MapEntry(key.toString(), value == true))),
          connectedDevices: fallbackConnected,
          deviceBinding: binding,
        );
      })();
}

class UiSummaryState {
  const UiSummaryState({
    required this.wards,
    required this.selectedWardId,
  });

  final List<Ward> wards;
  final String selectedWardId;

  Ward get selectedWard => wards.firstWhere(
        (item) => item.id == selectedWardId,
        orElse: () => wards.first,
      );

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
        selectedWardId: json['selectedWardId'] as String? ?? 'ward-1',
      );
}

class AppSnapshot {
  const AppSnapshot({
    required this.prefsState,
    required this.deviceRuntime,
    required this.uiSummary,
  });

  final AppPrefsState prefsState;
  final DeviceRuntimeState deviceRuntime;
  final UiSummaryState uiSummary;

  ControlForm get controlForm => prefsState.controlForm;
  TrustForm get trustForm => prefsState.trustForm;
  AppSettings get settings => prefsState.settings;
  List<Ward> get wards => uiSummary.wards;
  String get selectedWardId => uiSummary.selectedWardId;
  String get selectedAdapterId => deviceRuntime.selectedAdapterId;
  String? get activeDeviceId => deviceRuntime.activeDeviceId;
  Map<String, bool> get permissionGrants => deviceRuntime.permissionGrants;
  List<DeviceBinding> get connectedDevices => deviceRuntime.connectedDevices;
  DeviceBinding? get deviceBinding => deviceRuntime.deviceBinding;
  Ward get selectedWard => uiSummary.selectedWard;

  AppSnapshot copyWith({
    AppPrefsState? prefsState,
    DeviceRuntimeState? deviceRuntime,
    UiSummaryState? uiSummary,
    ControlForm? controlForm,
    TrustForm? trustForm,
    AppSettings? settings,
    List<Ward>? wards,
    String? selectedWardId,
    String? selectedAdapterId,
    String? activeDeviceId,
    Map<String, bool>? permissionGrants,
    List<DeviceBinding>? connectedDevices,
    DeviceBinding? deviceBinding,
    bool clearDeviceBinding = false,
    bool clearActiveDevice = false,
  }) {
    final nextPrefs = (prefsState ?? this.prefsState).copyWith(
      controlForm: controlForm,
      trustForm: trustForm,
      settings: settings,
    );
    final nextRuntime = (deviceRuntime ?? this.deviceRuntime).copyWith(
      selectedAdapterId: selectedAdapterId,
      activeDeviceId: activeDeviceId,
      permissionGrants: permissionGrants,
      connectedDevices: connectedDevices,
      deviceBinding: deviceBinding,
      clearDeviceBinding: clearDeviceBinding,
      clearActiveDevice: clearActiveDevice,
    );
    final nextSummary = (uiSummary ?? this.uiSummary).copyWith(
      wards: wards,
      selectedWardId: selectedWardId,
    );

    return AppSnapshot(
      prefsState: nextPrefs,
      deviceRuntime: nextRuntime,
      uiSummary: nextSummary,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'prefsState': prefsState.toJson(),
        'deviceRuntime': deviceRuntime.toJson(),
        'uiSummary': uiSummary.toJson(),
      };

  factory AppSnapshot.fromJson(Map<String, dynamic> json) {
    final prefsJson =
        (json['prefsState'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, dynamic>();
    final runtimeJson = (json['deviceRuntime'] as Map<dynamic, dynamic>? ??
            <dynamic, dynamic>{})
        .cast<String, dynamic>();
    final summaryJson =
        (json['uiSummary'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, dynamic>();

    if (prefsJson.isNotEmpty ||
        runtimeJson.isNotEmpty ||
        summaryJson.isNotEmpty) {
      return AppSnapshot(
        prefsState: AppPrefsState.fromJson(prefsJson),
        deviceRuntime: DeviceRuntimeState.fromJson(runtimeJson),
        uiSummary: UiSummaryState.fromJson(summaryJson),
      );
    }

    final legacyBinding = json['deviceBinding'] == null
        ? null
        : DeviceBinding.fromJson(
            (json['deviceBinding'] as Map<dynamic, dynamic>)
                .cast<String, dynamic>(),
          );

    return AppSnapshot(
      prefsState: AppPrefsState(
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
      ),
      deviceRuntime: DeviceRuntimeState(
        selectedAdapterId:
            json['selectedAdapterId'] as String? ?? 'health_layer',
        activeDeviceId: json['activeDeviceId'] as String? ?? legacyBinding?.deviceId,
        permissionGrants:
            ((json['permissionGrants'] as Map<dynamic, dynamic>? ??
                    <dynamic, dynamic>{})
                .map((key, value) => MapEntry(key.toString(), value == true))),
        connectedDevices:
            legacyBinding == null ? const <DeviceBinding>[] : <DeviceBinding>[legacyBinding],
        deviceBinding: legacyBinding,
      ),
      uiSummary: UiSummaryState(
        wards: ((json['wards'] as List<dynamic>? ?? <dynamic>[])
            .map((item) => Ward.fromJson(
                  (item as Map<dynamic, dynamic>).cast<String, dynamic>(),
                ))).toList(),
        selectedWardId: json['selectedWardId'] as String? ?? 'ward-1',
      ),
    );
  }

  factory AppSnapshot.seed() => const AppSnapshot(
        prefsState: AppPrefsState(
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
            gpsIntervalMinutes: 10,
            gpsAccuracyTargetM: 150,
            gpsRetryPoorAccuracyMinutes: 3,
            gpsMinDistanceM: 50,
            notifyNewData: true,
            notifyUploadSuccess: false,
            notifyManualSyncNeeded: true,
            notifyAppRestartedDev: true,
          ),
        ),
        deviceRuntime: DeviceRuntimeState(
          selectedAdapterId: 'health_layer',
          activeDeviceId: null,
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
          connectedDevices: <DeviceBinding>[],
          deviceBinding: null,
        ),
        uiSummary: UiSummaryState(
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
              emergencyNote:
                  'При тревоге сначала звонок родителю, затем врачу.',
              permissions: WardPermissions(
                vitals: true,
                location: true,
                alerts: true,
              ),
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
              permissions: WardPermissions(
                vitals: true,
                location: true,
                alerts: true,
              ),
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
              permissions: WardPermissions(
                vitals: true,
                location: false,
                alerts: true,
              ),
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
        ),
      );
}
