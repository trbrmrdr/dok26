import '../models/app_permission.dart';
import '../models/device_debug.dart';

class DeviceLabService {
  const DeviceLabService();

  List<DebugHostDevice> get hostDevices => const <DebugHostDevice>[
        DebugHostDevice(
          id: 'host-redmi-note-8t',
          name: 'Redmi Note 8T',
          platform: DebugPlatform.android,
          osVersion: 'Android 10 / API 29',
          identifier: '147734e1',
          status: 'подключён по adb',
          note:
              'Локально подтверждены root через su, BLE/GATT активность и данные Haylou Fun.',
        ),
        DebugHostDevice(
          id: 'host-iphone-xr',
          name: 'iPhone XR',
          platform: DebugPlatform.ios,
          osVersion: 'iOS 17.3.1',
          identifier: '00008020-00040C423E78003A',
          status: 'подключён wirelessly',
          note:
              'Физический iPhone доступен для запуска Flutter и проверки iOS permission flow.',
        ),
        DebugHostDevice(
          id: 'host-ipad-offline',
          name: 'iPad (Alexandr)',
          platform: DebugPlatform.ios,
          osVersion: 'iOS 17.5.1',
          identifier: '00008103-000511520E40801E',
          status: 'offline',
          note:
              'Для отладки нужен unlock, Developer Mode и подключение к той же сети или по кабелю.',
        ),
      ];

  List<AppPermissionDefinition> get permissions =>
      const <AppPermissionDefinition>[
        AppPermissionDefinition(
          id: 'android.notifications',
          title: 'Уведомления',
          required: true,
          summary:
              'Нужны, чтобы тревоги и сообщения доверенным лицам доходили сразу.',
          missingText:
              'Не дано: приложение не сможет гарантированно доставлять тревоги и статусы.',
        ),
        AppPermissionDefinition(
          id: 'android.apk_install',
          title: 'Автообновление APK',
          required: false,
          summary:
              'Нужно только для dev-автообновления: приложение сможет скачать новый APK и открыть системную установку.',
          missingText:
              'Не дано: новую версию можно скачать, но Android попросит вручную разрешить установку из этого приложения.',
        ),
        AppPermissionDefinition(
          id: 'android.bluetooth',
          title: 'Bluetooth / BLE scan',
          required: true,
          summary:
              'Нужен для поиска часов, pairing и чтения данных через vendor/BLE слой.',
          missingText: 'Не дано: добавить часы и читать BLE-данные нельзя.',
        ),
        AppPermissionDefinition(
          id: 'android.location',
          title: 'Точная геопозиция',
          required: true,
          summary:
              'На Android 10 BLE-поиск и геозоны упираются в location-права.',
          missingText: 'Не дано: BLE discover и геозоны будут неполноценны.',
        ),
        AppPermissionDefinition(
          id: 'android.body_sensors',
          title: 'Датчик пульса / Body sensors',
          required: false,
          summary:
              'Телефонный датчик пульса оставлен только как редкий debug-инструмент. Основной продуктовый путь часов идёт через BLE/vendor bridge и будущий Health Connect bridge.',
          missingText:
              'Не дано: phone body sensor debug не будет доступен. На обычный сбор данных часов это не влияет.',
        ),
        AppPermissionDefinition(
          id: 'android.health_connect',
          title: 'Health Connect',
          required: true,
          summary:
              'Нужен для Android L1-пути: чтения heart rate, SpO2 и steps из системного health layer, куда синхронизируются Mi Fitness и другие companion app.',
          missingText:
              'Не дано: Android health-layer не сможет читать данные из Health Connect.',
        ),
        AppPermissionDefinition(
          id: 'android.activity',
          title: 'Activity Recognition',
          required: false,
          summary:
              'Нужно для более корректных шагов, тренировок и фоновых триггеров движения.',
          missingText:
              'Не дано: шаги и тренировки будут зависеть только от часов и vendor app.',
        ),
        AppPermissionDefinition(
          id: 'android.background_location',
          title: 'Фоновая геолокация',
          required: false,
          summary:
              'Нужна для geofence и маршрутов после сворачивания приложения.',
          missingText:
              'Не дано: геозоны и фоновые маршрутные тревоги работать не будут.',
        ),
        AppPermissionDefinition(
          id: 'ios.notifications',
          title: 'Уведомления',
          required: true,
          summary:
              'Нужны для push-тревог и локальных предупреждений caregiver-сценария.',
          missingText:
              'Не дано: приложение не сможет доставлять тревожные сообщения.',
        ),
        AppPermissionDefinition(
          id: 'ios.bluetooth',
          title: 'Bluetooth',
          required: true,
          summary:
              'Нужен Mi Fitness и будущему vendor bridge для pairing с часами.',
          missingText: 'Не дано: iPhone не сможет подключить часы по BLE.',
        ),
        AppPermissionDefinition(
          id: 'ios.healthkit',
          title: 'HealthKit / Apple Health',
          required: true,
          summary:
              'Нужен для L1-слоя чтения пульса, сна, активности и других health samples.',
          missingText:
              'Не дано: приложение не сможет читать health-данные через Apple Health.',
        ),
        AppPermissionDefinition(
          id: 'ios.background_refresh',
          title: 'Background App Refresh',
          required: true,
          summary:
              'Нужен для фоновой синхронизации и актуализации snapshot после выхода из app.',
          missingText:
              'Не дано: фоновые обновления и автоматический sync станут ненадёжными.',
        ),
        AppPermissionDefinition(
          id: 'ios.location_always',
          title: 'Геопозиция Always',
          required: false,
          summary:
              'Нужна для геозон и маршрутов вне активного сеанса приложения.',
          missingText:
              'Не дано: маршрутные и geofence-сценарии будут ограничены foreground-режимом.',
        ),
        AppPermissionDefinition(
          id: 'ios.mi_fitness_health_sync',
          title: 'Mi Fitness -> Apple Health',
          required: true,
          summary:
              'Это app-level тумблер в Mi Fitness, который разрешает синхронизацию в Apple Health.',
          missingText:
              'Не дано: даже при наличии HealthKit данные из Mi Fitness в Health не попадут.',
        ),
        AppPermissionDefinition(
          id: 'web.notifications',
          title: 'Уведомления браузера',
          required: false,
          summary:
              'Браузер может показывать локальные уведомления, если сайт открыт и сам browser поддерживает Notification API.',
          missingText:
              'Не дано: web-версия не сможет показывать локальные browser notifications.',
        ),
        AppPermissionDefinition(
          id: 'web.location',
          title: 'Геопозиция браузера',
          required: false,
          summary:
              'Web-версия может запросить только foreground-геопозицию через браузерный geolocation prompt.',
          missingText:
              'Не дано: web-версия не сможет получить текущую GPS-точку из браузера.',
        ),
      ];

  Map<String, bool> get defaultPermissionGrants => const <String, bool>{
        'android.notifications': false,
        'android.apk_install': false,
        'android.bluetooth': false,
        'android.location': false,
        'android.body_sensors': false,
        'android.health_connect': false,
        'android.activity': false,
        'android.background_location': false,
        'ios.notifications': false,
        'ios.bluetooth': false,
        'ios.healthkit': false,
        'ios.background_refresh': false,
        'ios.location_always': false,
        'ios.mi_fitness_health_sync': false,
        'web.notifications': false,
        'web.location': false,
      };

  List<DebugWatchDevice> get watches => const <DebugWatchDevice>[
        DebugWatchDevice(
          id: 'haylou-rt-ls05s',
          title: 'HAYLOU RT / LS05s',
          platform: DebugPlatform.android,
          hostDeviceLabel: 'Redmi Note 8T · Android 10',
          state: DebugWatchState.verified,
          stateLabel: 'локально подтверждено',
          stateNote:
              'BLE-адрес, firmware, companion app и SQLite-таблицы уже подтверждены локальным дампом.',
          recommendedAdapterId: 'vendor_sdk',
          companionApp: 'Haylou Fun / com.yingsheng.hayloufun',
          bluetoothName: 'HAYLOU RT · 20:1B:88:F8:99:F4',
          firmware: 'LS05s · V21.01.004.2.1.1.3.51',
          dataRoute:
              'Watch -> BLE GATT -> companion app и/или системный health layer -> наш локальный sync',
          syncCadence:
              'По локальной базе: heart rate 144 слота/сутки (~10 минут), steps 24 слота/сутки (~1 час), workout HR ~10 секунд.',
          freshnessTarget:
              'Нормальная свежесть для MVP: pulse 5–15 минут, steps до 1 часа, workout почти сразу после ручного refresh в Haylou Fun.',
          availableActions: <String>[
            'pairing',
            'читать pulse',
            'читать steps',
            'читать workouts',
            'показать battery',
            'делать локальный debug snapshot',
          ],
          syncNowSteps: <String>[
            'Проверить на Android: Bluetooth включён, геолокация включена, Haylou Fun не ограничен battery saver.',
            'Поднести часы к телефону и открыть Haylou Fun. Дождаться, пока часы видны как connected.',
            'Потянуть главный экран Haylou Fun вниз или открыть карточку pulse/steps, чтобы companion app запросил свежий пакет.',
            'Если нужен новый pulse прямо сейчас, открыть на часах экран пульса и дождаться ручного измерения 20–30 секунд.',
            'Вернуться в это приложение и нажать "Обновить sync", чтобы забрать новый snapshot в наш state.',
          ],
          freshnessChecks: <String>[
            'На экране меняется "Обновлено" или "Последнее измерение", а не остаётся 2–3 дня назад.',
            'Меняются battery, pulse или шаги относительно предыдущего snapshot.',
            'Для тренировки появляется новый workout-блок или сдвигается время последней записи.',
            'Если обновились только steps раз в час, это нормально для bucket-схемы Haylou.',
          ],
          stepsToConnect: <String>[
            'Открыть Haylou Fun и залогиниться в companion app.',
            'Выдать Bluetooth, location и notifications.',
            'Запустить Add device и дождаться BLE-скана.',
            'После pairing читать свежие данные через L2, а системный health layer использовать только там, где companion app его реально наполняет.',
          ],
          troubleshooting: <String>[
            'Если данные старше часа: открыть Haylou Fun хотя бы один раз, не надеяться только на фоновый sync.',
            'Снять для Haylou Fun ограничения батареи и разрешить автозапуск/работу в фоне.',
            'Проверить Bluetooth, геолокацию и уведомления: на Android 10 BLE-скан без location может молчать.',
            'Если pulse не меняется, запустить ручное измерение на часах и снова открыть pulse card в companion app.',
            'Если новых данных нет совсем, переподключить часы в Haylou Fun и затем заново выполнить pairing в нашем приложении.',
          ],
          limitations: <String>[
            'Web напрямую к BLE не подключается.',
            'В текущем дампе sleep, SpO2 и stress таблицы есть, но sample-строки пока пустые.',
            'Internal companion bridge годится только для локального research/debug.',
          ],
          supportedDataTypes: <String>[
            'pulse',
            'steps',
            'exercise',
            'sleep table',
            'SpO2 table',
            'stress table',
            'device battery',
          ],
          requiredPermissionIds: <String>[
            'android.notifications',
            'android.bluetooth',
            'android.location',
            'android.body_sensors',
          ],
          metrics: <DebugMetricSeries>[
            DebugMetricSeries(
              id: 'pulse-day',
              label: 'Heart rate',
              unit: 'bpm',
              latestLabel: '74 bpm',
              history: <int>[74, 74, 87, 90, 96, 97, 103, 101, 102, 98, 101],
              state: DebugMetricState.cached,
              origin: DebugDataOrigin.real,
              stepSeconds: 600,
              recordedAtLabel: '12 апр 2026 · 16:10',
              updatedAtLabel: 'локальный dump SQLite/MMKV',
              cadenceLabel: 'каждые ~10 минут · 144 слота/сутки',
              note:
                  'В SQLite есть дневная запись и workout-сэмплы. Текущий снимок не realtime, а локальный dump.',
            ),
            DebugMetricSeries(
              id: 'steps-day',
              label: 'Steps',
              unit: 'steps',
              latestLabel: '127',
              history: <int>[0, 0, 0, 0, 0, 0, 0, 127],
              state: DebugMetricState.cached,
              origin: DebugDataOrigin.real,
              stepSeconds: 3600,
              recordedAtLabel: '12 апр 2026 · 16:00',
              updatedAtLabel: 'часовой слот из STEP_DATA_ENTITY',
              cadenceLabel: 'каждый час · 24 слота/сутки',
              note:
                  'Шаги пришли в STEP_DATA_ENTITY. Схема хранения почасовая, а не покадровая.',
            ),
            DebugMetricSeries(
              id: 'workout-pulse',
              label: 'Workout pulse',
              unit: 'bpm',
              latestLabel: 'avg 99 / max 108',
              history: <int>[74, 87, 90, 96, 97, 103, 101, 104, 106, 107, 103],
              state: DebugMetricState.live,
              origin: DebugDataOrigin.real,
              stepSeconds: 10,
              recordedAtLabel: '12 апр 2026 · workout session',
              updatedAtLabel: 'тренировочный блок c плотными samples',
              cadenceLabel: 'примерно каждые 10 секунд',
              note:
                  'Тренировочный блок уже содержит плотные heart-rate samples и годится для debug-графика.',
            ),
          ],
        ),
        DebugWatchDevice(
          id: 'redmi-watch-5-ios',
          title: 'Redmi Watch 5',
          platform: DebugPlatform.ios,
          hostDeviceLabel: 'iPhone XR · iOS 17.3.1',
          state: DebugWatchState.documented,
          stateLabel: 'сценарий описан',
          stateNote:
              'Подключение и Apple Health sync подтверждены официальной документацией Xiaomi, но локальный data dump ещё не снят.',
          recommendedAdapterId: 'health_layer',
          companionApp: 'Mi Fitness',
          bluetoothName: 'Redmi Watch 5XXXX',
          firmware: 'ожидаем после первого pairing',
          dataRoute:
              'Watch -> BLE -> Mi Fitness -> Apple Health / HealthKit -> наш iOS bridge -> сервер',
          syncCadence:
              'Ставим цель для MVP: latest sync 5-10 минут, history backfill 15 минут. Реальный фон и доступность зависит от Mi Fitness + HealthKit.',
          freshnessTarget:
              'Нормальная свежесть для MVP: vitals 5–15 минут после Mi Fitness/Health sync, sleep пакетно после ночного блока.',
          availableActions: <String>[
            'pairing',
            'читать pulse через HealthKit',
            'читать сон',
            'читать шаги',
            'читать SpO2',
            'рисовать свои графики в app',
          ],
          syncNowSteps: <String>[
            'Проверить на iPhone: Bluetooth включён, Background App Refresh активен для Mi Fitness и нашего приложения.',
            'Открыть Mi Fitness и дождаться подключения часов рядом с iPhone.',
            'Открыть health summary в Mi Fitness и инициировать refresh, затем проверить тумблер Apple Health.',
            'Если нужен новый pulse прямо сейчас, запустить измерение heart rate на часах.',
            'После этого открыть наше приложение и нажать "Обновить sync".',
          ],
          freshnessChecks: <String>[
            'Сдвигается время последней записи и меняются vitals в Apple Health / внутри нашего snapshot.',
            'Pulse и battery отличаются от предыдущего захода, а не висят на одном значении несколько дней.',
            'Sleep появляется не сразу днём, а после ночного блока: это нормальный пакетный сценарий.',
          ],
          stepsToConnect: <String>[
            'Установить Mi Fitness на iPhone и войти в Xiaomi Account.',
            'Выдать Bluetooth, notifications и HealthKit-доступы.',
            'Добавить часы по QR, Add device или Add model -> Redmi Watch 5.',
            'В Mi Fitness включить Profile -> Third-party data -> Health и выбрать данные для sync в Apple Health.',
          ],
          troubleshooting: <String>[
            'Если данные не обновляются, открыть Mi Fitness вручную: фоновый sync на iOS не всегда приходит без foreground-сессии.',
            'Проверить Background App Refresh, Bluetooth и HealthKit permissions.',
            'Проверить app-level тумблер Mi Fitness -> Apple Health: без него HealthKit останется пустым.',
            'Если нужен новый pulse сейчас, инициировать измерение на часах и только потом делать refresh в приложении.',
            'При долгой тишине перепривязать часы в Mi Fitness и пересогласовать HealthKit-доступы.',
          ],
          limitations: <String>[
            'Пока нет локального захвата реальной iOS базы или live-потока.',
            'Для production лучше опираться на HealthKit, а не на внутренности Mi Fitness.',
            'Без app-level тумблера Mi Fitness -> Apple Health L1-слой останется пустым.',
          ],
          supportedDataTypes: <String>[
            'heart rate',
            'steps',
            'sleep',
            'workouts',
            'SpO2',
            'stress',
            'notifications',
          ],
          requiredPermissionIds: <String>[
            'ios.notifications',
            'ios.bluetooth',
            'ios.healthkit',
            'ios.background_refresh',
            'ios.mi_fitness_health_sync',
          ],
          metrics: <DebugMetricSeries>[
            DebugMetricSeries(
              id: 'ios-pulse',
              label: 'Heart rate',
              unit: 'bpm',
              latestLabel: 'ожидаем live sample',
              history: <int>[72, 74, 73, 76, 78, 77, 79],
              state: DebugMetricState.expected,
              origin: DebugDataOrigin.demo,
              stepSeconds: 600,
              recordedAtLabel: 'после первого pairing',
              updatedAtLabel: 'ожидаем чтение из HealthKit',
              cadenceLabel: 'план: каждые 5–10 минут',
              note:
                  'Это preview-профиль для первого pairing. После реального sync заменим на фактические samples.',
            ),
            DebugMetricSeries(
              id: 'ios-sleep',
              label: 'Sleep',
              unit: 'min',
              latestLabel: 'ожидаем после ночи',
              history: <int>[420, 436, 412, 448, 439, 452, 441],
              state: DebugMetricState.expected,
              origin: DebugDataOrigin.demo,
              stepSeconds: 3600,
              recordedAtLabel: 'после первого ночного блока',
              updatedAtLabel: 'ожидаем агрегаты из Apple Health',
              cadenceLabel: 'по завершении sleep-блока',
              note:
                  'Через Apple Health ожидаем агрегированные sleep-блоки, а не прямой поток с часов.',
            ),
            DebugMetricSeries(
              id: 'ios-spo2',
              label: 'SpO2',
              unit: '%',
              latestLabel: 'ожидаем sample',
              history: <int>[96, 97, 97, 96, 98, 97, 97],
              state: DebugMetricState.expected,
              origin: DebugDataOrigin.demo,
              stepSeconds: 1800,
              recordedAtLabel: 'после первого sync окна',
              updatedAtLabel: 'ожидаем sample из HealthKit/Mi Fitness',
              cadenceLabel: 'по событию измерения или пакетно',
              note:
                  'SpO2 и stress рисуем как ожидаемые capability до первого реального чтения с iPhone.',
            ),
          ],
        ),
      ];

  AppPermissionDefinition permissionById(String permissionId) {
    return permissions.firstWhere(
      (item) => item.id == permissionId,
      orElse: () => permissions.first,
    );
  }

  DebugWatchDevice? watchByModel(String watchModel) {
    final normalized = watchModel.trim().toLowerCase();
    if (normalized.isEmpty) {
      return null;
    }

    for (final watch in watches) {
      final title = watch.title.toLowerCase();
      final bluetoothName = watch.bluetoothName.toLowerCase();
      if (title.contains(normalized) ||
          normalized.contains(title) ||
          bluetoothName.contains(normalized) ||
          normalized.contains(bluetoothName)) {
        return watch;
      }
    }

    return null;
  }

  DebugWatchDevice debugTestWatchForPlatform(DebugPlatform platform) {
    return watches.firstWhere(
      (item) =>
          item.platform == platform || item.platform == DebugPlatform.shared,
      orElse: () => watches.first,
    );
  }

  DebugWatchDevice watchById(String watchId) {
    return watches.firstWhere(
      (item) => item.id == watchId,
      orElse: () => watches.first,
    );
  }
}
