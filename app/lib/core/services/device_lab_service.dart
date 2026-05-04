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
              'Нужен для L1-слоя чтения пульса, сна, активности и других health-измерений.',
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
          recommendedAdapterId: 'haylou_fitcloud_sdk',
          companionApp: 'Haylou Fun / com.yingsheng.hayloufun',
          bluetoothName: 'HAYLOU RT · 20:1B:88:F8:99:F4',
          firmware: 'LS05s · V21.01.004.2.1.1.3.51',
          dataRoute:
              'Watch -> FitCloud SDK BLE bridge -> WatchLayer -> local outbox. Health Connect и generic BLE остаются fallback.',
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
            'В текущем дампе sleep, SpO2 и stress таблицы есть, но строки измерений пока пустые.',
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
        ),
        DebugWatchDevice(
          id: 'amazfit-zepp-app-sdk-reference',
          title: 'Amazfit / Zepp App SDK reference',
          platform: DebugPlatform.shared,
          hostDeviceLabel: 'Zepp App on Android / iOS',
          state: DebugWatchState.pending,
          stateLabel: 'phone SDK-канал в разработке',
          stateNote:
              'Целевая ветка: часы синхронизируются в Zepp App на телефоне, а Zepp SDK отдаёт разрешённые health data нашему приложению или серверу.',
          recommendedAdapterId: 'zepp_app_sdk',
          companionApp: 'Zepp App',
          bluetoothName: 'Amazfit / Zepp watch via Zepp App',
          firmware: 'Zepp App SDK target',
          dataRoute:
              'Watch -> Zepp App -> Zepp SDK bridge -> наш /mobile/health/chunks ingest',
          syncCadence:
              'Цель: читать свежий пакет сразу после sync часов в Zepp App; Health Connect не участвует в основном пути.',
          freshnessTarget:
              'Боевой быстрый путь без зависимости от Health Connect: свежий health chunk должен приходить после Zepp App sync / SDK callback.',
          availableActions: <String>[
            'получать heart rate из Zepp App SDK',
            'получать SpO2 из Zepp App SDK',
            'получать steps из Zepp App SDK',
            'получать sleep/workout history из Zepp App SDK, если разрешено SDK',
            'отправлять health chunks на сервер как source_adapter_id=zepp_app_sdk',
          ],
          syncNowSteps: <String>[
            'Установить Zepp App и подключить часы штатным pairing flow.',
            'Выдать Zepp App все нужные permissions и выполнить sync часов.',
            'Авторизовать наш SDK bridge / app access к данным Zepp.',
            'Запустить SDK read/sync и проверить новый health chunk на сервере.',
          ],
          freshnessChecks: <String>[
            'В health_chunks появляется source_adapter_id=zepp_app_sdk.',
            'В samples есть hr/spo2/steps/battery с timestamp из Zepp data.',
            'meta содержит zeppAccountId, zeppDeviceId, zeppAppVersion и sdkVersion, если SDK их отдаёт.',
            'Health Connect может быть выключен, но Zepp SDK chunk всё равно приходит после sync Zepp App.',
          ],
          stepsToConnect: <String>[
            'Приоритет теста: любые популярные Amazfit-часы, которые штатно работают с Zepp App.',
            'Подключить phone-side SDK bridge в Android/iOS слой.',
            'Смаппить SDK model в наш DeviceVitalRecord / DeviceMetricRecord / health chunk contract.',
            'Проверить ручной sync Zepp App -> SDK -> сервер, затем фоновый callback/refresh.',
          ],
          troubleshooting: <String>[
            'Если chunks не приходят: проверить, что Zepp App действительно сделал sync часов и SDK session авторизована.',
            'Если pulse пустой: проверить, отдаёт ли SDK continuous/latest heart-rate или только history после sync.',
            'Если SpO2 не обновляется: проверить, отдаёт ли SDK ручные измерения отдельно от автоматического мониторинга.',
            'Если фон молчит: проверить, есть ли у SDK push/callback, или нужен наш periodic refresh после Zepp App sync.',
          ],
          limitations: <String>[
            'Это не Health Connect и не приложение на часах: нужен именно SDK/API доступ к данным Zepp App.',
            'Свежесть ограничена тем, как быстро часы синхронизируются в Zepp App и что отдаёт SDK.',
            'Без SDK callbacks придётся делать controlled polling, но источник всё равно Zepp App SDK.',
          ],
          supportedDataTypes: <String>[
            'heart rate',
            'SpO2',
            'steps',
            'sleep',
            'workouts',
            'device battery',
            'Zepp account/device metadata',
          ],
          requiredPermissionIds: <String>[
            'android.notifications',
          ],
        ),
        DebugWatchDevice(
          id: 'redmi-watch-5-active-android',
          title: 'Redmi Watch 5 Active',
          platform: DebugPlatform.android,
          hostDeviceLabel: 'Redmi Note 8T · Android 10',
          state: DebugWatchState.verified,
          stateLabel: 'локально подтверждено',
          stateNote:
              'Mi Fitness на Redmi Note 8T уже содержит bound-device запись, а Health Connect отдал нашему приложению pulse из источника Mi Fitness.',
          recommendedAdapterId: 'health_layer',
          companionApp: 'Mi Fitness / com.xiaomi.wearable',
          bluetoothName: 'Redmi Watch 5 Active · 04:DA:28:B8:10:D7',
          firmware: 'ожидаем из Mi Fitness после отдельного device dump',
          dataRoute:
              'Watch -> Mi Fitness -> Android Health Connect -> WatchLayer/system health -> local outbox.',
          syncCadence:
              'Пульс приходит в Health Connect пачками после sync Mi Fitness; локально подтверждён 30-минутный HR window и чтение latest pulse нашим L1 collector.',
          freshnessTarget:
              'Нормальная свежесть для MVP: pulse 5-15 минут после foreground sync в Mi Fitness, steps/calories могут приходить пакетно с большей задержкой.',
          availableActions: <String>[
            'читать pulse через Health Connect',
            'читать SpO2 через Health Connect',
            'читать steps через Health Connect',
            'отправлять health chunk на сервер как android_health_layer',
            'держать pairing и transport внутри Mi Fitness',
          ],
          syncNowSteps: <String>[
            'Проверить, что Health Connect установлен и Watch Guard получил read-доступы к heart rate, SpO2 и steps.',
            'Открыть Mi Fitness, дождаться connected для Redmi Watch 5 Active и выполнить refresh/sync часов.',
            'Если нужен новый pulse прямо сейчас, запустить ручное измерение heart rate на часах.',
            'Вернуться в Watch Guard и нажать Health sync / Sync Health Connect now.',
            'Проверить карточку "Последний Health Connect пакет": источник должен быть Mi Fitness, pulse должен быть виден отдельной строкой.',
          ],
          freshnessChecks: <String>[
            'В Health Connect есть запись от com.xiaomi.wearable с client_id, содержащим hr.',
            'В Watch Guard появляется DeviceVitalRecord с sourceLabel=Mi Fitness и sourceAdapterId android_health_layer или android_health_background.',
            'В server upload появляется health chunk с sourcePackageName com.xiaomi.wearable.',
            'Если экран показывает только ready без пакета, Mi Fitness ещё не записал новые rows или Watch Guard не имеет read-доступов.',
          ],
          stepsToConnect: <String>[
            'Установить Mi Fitness и войти в Xiaomi Account.',
            'В Mi Fitness добавить Redmi Watch 5 Active штатным flow внутри Mi Fitness.',
            'Выдать Mi Fitness Bluetooth, Location и Health Connect write-доступы.',
            'В Health Connect открыть App permissions и выдать Watch Guard read-доступы к heart rate, SpO2 и steps.',
            'Использовать Health Layer как основной Android route; Xiaomi Wearable SDK adapter в приложении выделен отдельно, но bridge пока не подключён.',
          ],
          troubleshooting: <String>[
            'Если Mi Fitness не видит часы, проверять это внутри Mi Fitness: наш L1 path не выполняет pairing Xiaomi-часов.',
            'Если Mi Fitness показывает свежий пульс, но Watch Guard пустой, открыть Health Connect и проверить, что Mi Fitness имеет write-доступ, а Watch Guard read-доступ.',
            'Если Health Connect содержит старые HR rows, открыть Mi Fitness foreground и принудительно обновить часы рядом с телефоном.',
            'Если pulse не меняется, запустить ручное измерение на часах и дождаться, пока Mi Fitness запишет новый HR window.',
            'Если данные уже есть, но UI выглядит пустым, смотреть строку Pulse в карточке последнего Health Connect пакета и экран "Данные".',
          ],
          limitations: <String>[
            'Mi Fitness pairing и device transport остаются внутри Mi Fitness.',
            'Найденный com.xiaomi.wearable health provider закрыт signature/privileged permission и не является обычным SDK route для стороннего APK.',
            'Внешний Xiaomi account/API route не является целевым путём этой задачи: строим только watch/app SDK bridge и Health Connect fallback.',
          ],
          supportedDataTypes: <String>[
            'heart rate',
            'SpO2',
            'steps',
            'calories',
            'sleep',
            'exercise',
          ],
          requiredPermissionIds: <String>[
            'android.health_connect',
            'android.notifications',
            'android.bluetooth',
            'android.location',
            'android.activity',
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

  DebugWatchDevice watchById(String watchId) {
    return watches.firstWhere(
      (item) => item.id == watchId,
      orElse: () => watches.first,
    );
  }
}
