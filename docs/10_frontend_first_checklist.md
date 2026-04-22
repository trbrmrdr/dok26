# Frontend First Checklist

Этот файл нужен как основной и единственный статус-файл по приложению.
Здесь держим:

- что уже сделано;
- что осталось;
- в каком порядке идём дальше;
- какая рабочая архитектура получилась на текущем этапе.

Принцип:

- сначала доводим `Flutter app`, чтобы приложение уже работало локально;
- `web-app / Preview` держим как reference и будущий dashboard;
- сервер не смешиваем с текущей фронтовой разработкой;
- всё, что требует реального API, помечаем отдельно как `server handoff`.
- demo-данные не рисуем по умолчанию: только по явному запросу пользователя;
- в боевом пути оставляем только два persistent-хранилища: `SharedPreferences` и `SQLite`;
- root / internal companion DB не считаем production-путём и не держим его в основном runtime;
- текущая цель: Android-приложение само собирает разрешения, GPS и данные часов локально, а сервер вернётся следующим этапом.

## 0. Фокус этапа

- [x] Зафиксировать, что текущий главный контекст — `frontend first`
- [x] Отделить серверные задачи в другой файл
- [x] Принять правило: сначала рабочее приложение, потом отправка данных на сервер

## 1. Базовый shell и навигация

- [x] Есть `BaseScreen`
- [x] Есть общий mobile shell
- [x] Есть базовая навигация между экранами
- [x] Есть `AppController` как единая точка orchestration
- [x] Убрать `AppSnapshot` и держать state раздельно: `prefs / runtime / ui summary`
- [ ] Упростить `AppController`, оставив в нём только orchestration
- [x] Разрезать монолит `AppController` на соседние runtime/device части без отдельного coordinator-слоя
- [ ] Убрать `debug`-типы из публичного state и экранов
- [ ] Подготовить shell к нескольким телефонам и нескольким часам

## 2. Подключение устройства и device flow

- [x] Есть `ConnectScreen`
- [x] Есть `DevicesLabScreen`
- [x] Есть выбор источника данных
- [x] Есть подсказки по sync для часов
- [x] Есть временный device lab и текущий connect flow
- [ ] Убрать debug profiles из UI
- [ ] Сделать реальный flow подключения без mock-binding
- [ ] Показать список реально подключённых часов
- [ ] Добавить состояние: `подключено / не подключено / требуется открыть companion app`

## 3. Мониторинг и рабочие экраны

- [x] Есть `HomeScreen`
- [x] Есть `MonitorScreen`
- [x] Есть `ProfileScreen`
- [x] Есть `SettingsScreen`
- [x] Есть `MedicalCardScreen`
- [x] Есть `WardsScreen`
- [x] Есть chart sheet и графики
- [ ] Довести monitor до режима `реальный runtime summary`, а не demo/mixed
- [ ] Показать отдельно: `когда измерено`, `когда получено`, `когда синхронизировано`
- [ ] Добавить компактный device status block на главный экран
- [ ] Добавить баннер stale-data с понятным действием

## 4. Локальное хранение

- [x] Есть `SharedPreferences` для короткого состояния
- [x] Приложение переживает перезапуск на уровне UI-state
- [x] Добавить отдельную локальную БД
- [x] Добавить базовые SQLite tables для `vitals` и `location`
- [x] Свести persistent storage только к двум слоям: `SharedPreferences` и `SQLite`
- [x] Хранить в `SharedPreferences` только короткое состояние: onboarding, settings, active device ids, UI flags
- [x] Хранить в `SQLite` только длинные данные: vitals, gps, device state, sync state
- [ ] Убрать остаточное дублирование runtime-state между `ui summary` и локальным summary из SQLite
- [ ] Хранить локально devices, vitals queue, location queue, sync state
- [ ] После server ack переводить записи в `uploaded`, а cleanup делать позже отдельной policy
- [ ] Добавить API client mask со stub-реализацией без сервера
- [ ] Оставлять в телефоне только последний summary и короткий operational trail

## 5. Слои получения данных

- [x] Есть 3 адаптера: `L1 / L2 / L3`
- [x] Есть mock connect и mock fetchLatest
- [ ] Перевести `L1 / L2 / L3` из mock-состояния в реальные Android collectors
- [ ] Убрать debug device catalog из collectors flow
- [ ] Перейти от одного выбранного слоя к supervisor-модели
- [ ] Запускать `L1 + L2` параллельно
- [ ] Держать `L3` только как rooted service layer
- [x] Перевести боевой `L2` Android BLE path с single-summary на живой batch ingest
- [ ] Убрать `fetchLatest()` из оставшихся mock collector-путей
- [ ] Добавить dedupe и нормализацию samples
- [ ] Сделать production-путь для часов через Android bridge / system integrations, без чтения companion DB через root

Короткий статус:

- acquisition слой в коде пока mock;
- `SyncCoordinator` ещё не supervisor;
- production ingest для обычных часов ещё не закрыт;
- подробный смысл и границы смотри в `03_collection_layers.md`;
- handoff после collector layer смотри в `04_sync_and_server.md`.

## 6. Настройки, GPS и policy

- [x] Есть базовые sync settings
- [x] Есть push/geofence/fallback флаги
- [x] Добавить GPS policy settings:
- [x] `gps_interval_minutes`
- [x] `gps_accuracy_target_m`
- [x] `gps_retry_poor_accuracy_minutes`
- [x] `gps_min_distance_m`
- [x] Добавить notification settings в frontend policy:
- [x] `notify_new_data`
- [x] `notify_upload_success`
- [x] `notify_manual_sync_needed`
- [x] `notify_app_restarted_dev`

## 7. Уведомления и background

- [x] UI под уведомления уже заложен
- [ ] Реализовать реальные local notifications без dev-spam
- [ ] Реализовать background sync scheduler
- [ ] Реализовать reboot restore для Android
- [x] Добавить dev-уведомление: приложение поднялось после ребута
- [ ] Добавить dev-уведомление: новые данные получены
- [ ] Добавить dev-уведомление: данные успешно отправлены
- [ ] Добавить уведомление: нужен ручной sync

## 8. Web-app / Preview

- [x] Есть `Preview` как reference-верстка
- [x] Flutter web собирается и работает как preview shell
- [ ] Явно показать в web, какие функции недоступны
- [ ] Сделать web режим только серверным viewer
- [ ] Убрать ожидание, что web может подключать часы
- [ ] Подготовить web к чтению summary с сервера

## 9. Что считаем “приложение уже работает”

Этап можно считать рабочим, когда:

- [ ] приложение поднимается после перезапуска
- [ ] телефон помнит подключённые часы
- [ ] есть локальная очередь vitals/location
- [ ] видны последние данные по устройству и пользователю
- [ ] stale-data сценарий понятен пользователю
- [ ] есть локальные уведомления
- [ ] есть подготовка данных к отправке на сервер

## 10. Что не делаем в этом контексте

- [x] Не строим сейчас полноценный сервер
- [x] Не тащим SQL и API в текущий frontend flow
- [x] Не завязываем приложение на готовность backend

## 11. Ближайший план

### Sprint A

- [x] Разделить state на `prefs / runtime / ui summary`
- [x] Подготовить device runtime model
- [ ] Упростить `AppController`
- [ ] Убрать `debug` из shell/device flow
- [x] Свести permission lifecycle к static `AppPrefsStore`, без отдельного service-файла
- [ ] Довести singleton/static runtime controllers: gps, watch collector, notifications, app runtime

### Sprint B

- [x] Ввести локальную БД
- [x] Добавить базовые SQLite tables для vitals/location
- [x] Перенести device state и sync state в SQLite
- [x] Перенести onboarding/runtime flags в SharedPreferences
- [x] Вывести лишний runtime trail из обязательной архитектуры
- [ ] Добавить чтение pending batch из SQLite и upload state transitions
- [ ] Добавить API client mask и stub client
- [ ] Перевести экраны на чтение из локального summary

### Sprint C

- [ ] Добавить `CollectorSupervisor`
- [ ] Перевести список устройств на реальные connected devices
- [ ] Включить параллельную работу `L1 + L2`
- [ ] Оставить `L3` только для dev/test и по явному запросу
- [ ] Убрать root-companion ingest из основного user flow
- [ ] Поднять нормальный Android watch bridge без root-path

### Sprint D

- [ ] Добавить notifications
- [ ] Добавить полноценный headless/background flow
- [x] Сделать GPS auto-start после выдачи разрешений и после рестарта приложения/телефона
- [ ] Подготовить данные к server handoff

## 12. Server handoff boundary

Сейчас этот блок на паузе и не является blocker'ом для локального Android MVP.

В серверный контекст передаём только после завершения frontend-first этапа:

- [ ] минимальные payload'ы готовы
- [ ] локальная очередь готова
- [ ] есть понятный `queued -> uploaded -> cleanup` flow
- [ ] есть device/user ids на стороне приложения

## 13. Лог по этапу 5

### 2026-04-18

- подтверждено, что acquisition layer в коде пока mock;
- подтверждено, что `SyncCoordinator` ещё не supervisor;
- подтверждено, что `RuntimeStoreService` — это пока trail, а не полноценный collector queue;
- подтверждено, что settings для GPS и dev-уведомлений уже заведены и готовы для следующего шага;
- следующее продолжение этапа 5 должно идти от контракта collector'ов, а не от экрана device lab.
- для следующего шага по local DB зафиксировано, что SQLite уже стал источником хранения, но GPS пока только one-shot, server batch upload ещё не поднят, а `ack` не меняет `upload_state` в SQLite;
- рабочий план продолжения по GPS, локальному хранению, `Haylou` bridge и серверному этапу сведён в этот файл.

### 2026-04-19

- `02_local_storage.md` приведён к реальному состоянию кода: локальная БД уже есть, но outbox pipeline ещё не доведён;
- прикладная разбивка задач по сервисам и файлам сведена в этот файл как единый backlog;
- критерии готовности для `SQLite`, `GPS auto-policy`, локального runtime и `Haylou` bridge тоже сведены сюда;
- текущий фокус остаётся тем же: `GPS auto-policy -> SQLite batch upload -> ack/uploaded -> живой Haylou bridge`.
- дублирующие статусные файлы удалены, главным статусом остался только этот документ.

### 2026-04-21

- принята новая директива: production-путь не должен опираться на root и чтение companion DB;
- demo-данные оставляем только как отдельный opt-in режим по кнопке, а не как default fallback;
- persistent storage упрощаем до двух слоёв: `SharedPreferences` для короткого state и `SQLite` для длинных данных;
- `L1 / L2 / L3` должны стать реальными рабочими collectors, а не оставаться mock;
- главный акцент до сервера: Android runtime должен сам стартовать, сам собирать GPS и данные часов, сам восстанавливаться после сбоев и ребута.
- demo fallback в monitor/home/devices переведён в ручной режим по кнопке;
- automatic rooted `Haylou` sync убран из обычного refresh-пути;
- seed/demo history больше не подмешивается в боевые графики, если demo-режим не включён вручную.
- Android `BOOT_COMPLETED` теперь не только шлёт notification, но и ставит recovery-флаг в `SharedPreferences` для следующего запуска приложения;
- при следующем старте Flutter-runtime этот recovery-флаг читается, GPS policy поднимается сразу и получает немедленный `triggerNow`, если разрешения и GPS уже доступны;
- dev-notification о рестарте больше не срабатывает на каждый обычный запуск приложения: теперь она привязана именно к recovery после ребута телефона;
- GPS policy больше не останавливается на `paused/hidden`, если Android-процесс жив; стоп остаётся только на `detached`.
- permission lifecycle теперь лежит прямо в `AppPrefsStore`: разрешения запрашиваются один раз, потом состояние только перепроверяется;
- `AppController` разрезан на соседние `runtime` / `device` части, а основной файл стал заметно меньше и остался orchestration-точкой;
- добавлен первый живой `L2` non-root Android BLE bridge: real device refresh теперь идёт не через mock `fetchLatest()`, а через GATT-сессию с попыткой читать стандартные `battery`, `heart-rate` и `PulseOx`, если часы реально отдают стандартные характеристики;
- `L2` bridge теперь пишет не только итоговый summary, но и batch живых BLE sample-записей в SQLite, если во время сессии приходят реальные measurements;
- для `Vendor SDK / BLE` ручной connect по форме отключён: production flow теперь идёт через реальный scan/pair/add device;
- если BLE bridge получил только частичный sample, приложение больше не подменяет недостающие значения фейком и честно показывает partial-sync статус.
- добавлен `device_state_samples` в SQLite: теперь состояние часов (`connected`, `battery`, `sync_state`, `status_text`, `GATT counts`) тоже пишется в локальную БД, а не живёт только в UI snapshot/runtime trail;
- `Settings` теперь показывает последний `device state` из SQLite и отдельные `device rows/pending device rows`.
- `RuntimeStoreService` полностью убран; обязательный runtime-path теперь держится только на `SharedPreferences + SQLite`;
- `BOOT_COMPLETED`, `LOCKED_BOOT_COMPLETED` и `MY_PACKAGE_REPLACED` помечают recovery и открывают путь к автоматическому восстановлению runtime при следующем запуске приложения.
- добавлен native `RuntimeForegroundService`: после старта и после ребута Android держит foreground runtime с heartbeat, чтобы локальный collector-path не засыпал сразу после сворачивания UI;
- runtime snapshot теперь знает про `runtimeServiceActive / startedAt / heartbeat / reason`, а `Settings`, `Devices` и `Monitor` показывают этот статус;
- `UiSummaryState` теперь пересобирается из локального SQLite summary после refresh, чтобы графики и карточки сильнее опирались на реальные локальные записи, а не на отдельный ручной snapshot;
- `L2` non-root bridge расширен vendor-heuristic fallback: после стандартных `Battery / HeartRate / PulseOx` он пытается читать/слушать vendor-readable/notifiable characteristics и сохраняет пригодные `pulse/spo2` samples в SQLite.
- `RuntimeForegroundService` теперь поднимает собственный headless Flutter engine с entrypoint `backgroundMain`, без необходимости открывать `MainActivity` и поднимать Flutter UI;
- background runtime сам читает `SharedPreferences`, сам пишет в `SQLite`, сам крутит GPS и BLE ticks для активного устройства;
- `BOOT_COMPLETED / LOCKED_BOOT_COMPLETED / MY_PACKAGE_REPLACED` больше не поднимают UI: после ребута и обновления стартует только headless/background runtime;
- тот же `L2` standard + vendor-heuristic BLE collector теперь доступен и в headless/background пути, а не только из UI refresh.
- основной `app_controller.dart` дополнительно ужат до тонкого public API и orchestration-точки, а runtime/device логика ещё сильнее вытолкнута в соседние part-файлы без возврата к отдельным service/coordinator слоям;
- non-root BLE collector теперь сначала пробует vendor-priority UUID families для Xiaomi/Redmi/Haylou-подобных часов и только затем падает в общий vendor sweep, и это одинаково работает и в foreground, и в headless runtime.

## 14. Краткий статус

### Что уже сделано

- [x] Собран Flutter shell и базовая навигация.
- [x] `AppSnapshot` полностью убран, state теперь хранится раздельно.
- [x] BLE scan, pairing и GATT session уже работают на Android.
- [x] Реальные найденные устройства уже попадают в runtime и могут стать активными.
- [x] Локальная SQLite-база для `vitals` и `location` уже есть.
- [x] GPS уже реально читается и сохраняется локально.
- [x] `Settings` и `Monitor` уже читают локальные записи.
- [x] Policy-поля для GPS и уведомлений уже заведены и редактируются в UI.
- [x] Есть черновой permission lifecycle и черновой GPS policy loop.
- [x] Permission lifecycle сведён к `SharedPreferences` и модели `запросить один раз -> дальше только проверять`.
- [x] Есть минимальные local notifications и расширенный reboot/update hook.
- [x] После реального ребута или обновления приложения есть recovery-signal в `SharedPreferences` и recovery-path при следующем запуске приложения.
- [x] После старта приложения и после ребута поднимается native foreground runtime service с heartbeat.
- [x] После старта, ребута и обновления поднимается автономный headless/background runtime без необходимости открывать Flutter UI.
- [x] Есть первый живой non-root Android BLE bridge для `L2`.
- [x] Headless/background runtime пишет GPS и BLE sample/state записи в локальную SQLite.
- [x] `Settings`, `Monitor` и `Devices` уже показывают статус runtime service и последние локальные runtime timestamps.
- [x] Device/sync trail начал переезжать в SQLite через `device_state_samples`.
- [x] `RuntimeStoreService` полностью убран из production-path.
- [x] `LocalDatabaseService` убран: контроллер работает напрямую с SQLite backend.
- [x] `SyncCoordinator` убран: реестр адаптеров теперь статический.
- [x] В `Settings` уже есть ручная очистка локальной SQLite для текущего ward/device.
- [x] Demo-данные теперь включаются только вручную по кнопке.
- [x] Production-path больше не использует root-companion bridge внутри приложения.
- [x] Основной `app_controller.dart` дополнительно ужат и теперь держит только тонкий public API и orchestration.
- [x] `L2` BLE collector сначала идёт по vendor-priority UUID families, потом по общему heuristic sweep.

### Что ещё не сделано

- [ ] `fetchLatest()` ещё остаётся только у непереведённых mock adapters.
- [ ] `AppController` всё ещё можно резать дальше, но основной файл уже стал заметно тоньше.
- [ ] Web ещё не доведён до честного `viewer only` режима.
- [ ] Полный боевой путь для не-root часов всё ещё не закрыт: `L2` уже живой, умеет standard + vendor-priority + heuristic BLE metrics, но vendor-specific часы всё ещё не гарантированы все подряд.
- [ ] Локальное хранение `device status / sync state` уже перенесено в SQLite, но `ui summary` ещё не убран полностью из prefs/runtime-контура.
- [ ] `AppController` всё ещё держит слишком много runtime-логики и должен стать тоньше.

### Что сейчас на паузе

- [ ] Реальный upload batch на сервер.
- [ ] `ack -> uploaded -> cleanup`.
- [ ] Server API и server-backed UI.
- [ ] Полноценный iOS runtime.

## 15. Что осталось до локального Android MVP

- [ ] Закрыть permission lifecycle в боевом режиме.
- [x] Закрыть GPS auto-policy в боевом режиме.
- [ ] Довести локальную базу как основной источник истины для vitals и GPS.
- [ ] Перевести часы на реальный non-root Android bridge.
- [ ] Упростить `AppController`, оставив orchestration.
- [x] Добавить рабочие local notifications.
- [x] Добавить полностью автономный reboot/background сценарий.
- [ ] Довести UI до режима чтения только реальных локальных данных.
- [x] Вынести demo-данные в отдельный ручной режим показа.
- [x] Добавить recovery-path после `BOOT_COMPLETED` на следующем запуске приложения.

## 16. Активный порядок работ до сервера

### Этап A. Разрешения и проверки

- [ ] Довести lifecycle `запросить один раз -> дальше только проверять`.
- [ ] Проверять отдельно: Bluetooth permission, Bluetooth enabled, location permission, location service, background location, notifications.
- [ ] При `denied / revoked / disabled / denied forever` не крутить бесконечные запросы, а переводить сценарий в manual action.
- [ ] Хранить onboarding и short runtime flags только в `SharedPreferences`.
- [ ] Убрать дублирование permissions в нескольких местах.

### Этап B. Локальная база и хранение

- [x] Оставить SQLite единственным источником истины для `vitals` и `location`.
- [x] Хранить в каждой записи `measured_at_iso`, `received_at_iso`, `source_adapter_id`, `upload_state`.
- [ ] Добавить локальное хранение статуса устройств и sync state без смешения с UI/runtime trail.
- [x] Начать хранить статус устройств и sync state в SQLite через `device_state_samples`.
- [x] Не удалять локальные записи автоматически до возврата серверного этапа.
- [x] Полностью убрать `RuntimeStoreService` из production-path.
- [x] Убрать `AppSnapshot` из persistent-архитектуры.
- [x] Добавить ручной путь удаления локальных `vitals/location` без server cleanup.

### Этап C. GPS

- [x] Запустить GPS не только по кнопке, но и по настоящему policy loop.
- [x] Использовать `gpsIntervalMinutes` как обычный интервал.
- [x] Использовать `gpsRetryPoorAccuracyMinutes` как ускоренный retry при плохой точности.
- [x] Использовать `gpsMinDistanceM` как фильтр против почти одинаковых точек.
- [x] При хорошей точке сохранять её и возвращаться к обычному интервалу.
- [x] При плохой точке сохранять факт capture, но планировать ускоренный retry.
- [x] Автоматически стартовать GPS после выдачи разрешений.
- [x] Автоматически поднимать GPS policy после рестарта телефона.

### Этап D. Часы и живые данные

- [ ] Убрать остатки debug-device flow из боевого сценария.
- [ ] Довести список реальных подключённых часов как основной источник в UI.
- [x] Перевести боевой `L2` Android BLE путь на sample/batch ingest.
- [x] Подключить первый живой non-root Android bridge для часов.
- [x] Сохранять реальные `pulse/spo2` samples в SQLite, если часы отдают стандартные BLE measurements или heuristic vendor packets.
- [x] Не подмешивать seed/demo history в боевые графики.
- [x] Убрать root-path из production app-flow и native bridge.

### Этап E. Локальный runtime

- [x] Добавить рабочие local notifications.
- [x] Добавить полностью автономный headless/background сценарий для Android.
- [x] Показать в UI честные статусы: `данные ещё не получены`, `нужен ручной sync`, `permissions required`, `bluetooth off`.
- [x] Довести `Monitor`, `Settings`, `Devices` до режима чтения локальных данных и runtime service статуса.
- [x] Вынести demo-данные в отдельный экран/режим и показывать их только по кнопке.
- [x] Убрать dev-spam от `notifyAppRestartedDev` на каждый обычный старт и привязать его только к реальному reboot recovery.

## 17. Что вернётся после сервера

- [ ] Реальный upload batch на сервер.
- [ ] Переход `queued -> uploaded -> cleanup`.
- [ ] Server API для принятия и чтения данных.
- [ ] Server-backed UI и web viewer.
- [ ] Хранение и чтение всей истории через базу сервера.

## 18. Итоговая рабочая архитектура

Сейчас рабочая архитектура приложения такая:

- `UI layer`
- `AppController` как orchestrator
- `SharedPreferences` через `AppPrefsStore` как короткое хранилище: settings, onboarding, active ids, UI flags
- `SQLite` как длинное локальное хранилище: vitals, GPS, device state, sync state
- `RuntimeForegroundService` как native Android runtime-holder, который после старта и ребута поднимает headless Flutter engine и держит локальный collector без UI
- `DeviceScanService` для Android BLE scan / pairing / session
- `LocationCaptureService` для GPS capture и `GpsPolicyService` для policy loop
- `Permission lifecycle` в `AppPrefsStore` для модели `запросить один раз -> дальше только проверять`
- `Gps controller` как singleton/static runtime service для capture, retry и restart
- `Watch collector controller` как singleton/static runtime service для часов и sample ingest, где боевой Android `L2` уже идёт через non-root BLE bridge и heuristic vendor fallback
- `Notification controller` как singleton/static runtime service для local notifications
- `PlatformBridgeService + Android MethodChannel` для Android runtime checks и системных вызовов
- `ConnectorRegistry + ConnectorAdapter` как текущий лёгкий реестр слоёв без отдельного coordinator файла
- `Root/internal companion path` не является production-архитектурой и должен остаться только для test/dev
- `ServerService` пока mock и не является активным blocker'ом

Целевой локальный поток до серверного этапа:

`permissions check -> watch collectors + gps controller -> normalize -> sqlite -> ui summary -> local notifications`

Целевой поток после возврата к серверу:

`permissions -> collector / gps capture -> normalize -> sqlite -> outbox -> server -> ack -> cleanup -> server-backed ui`
