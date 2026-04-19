# Frontend First Checklist

Этот файл нужен как основной рабочий список.

Принцип:

- сначала доводим `Flutter app`, чтобы приложение уже работало локально;
- `web-app / Preview` держим как reference и будущий dashboard;
- сервер не смешиваем с текущей фронтовой разработкой;
- всё, что требует реального API, помечаем отдельно как `server handoff`.

## 0. Фокус этапа

- [x] Зафиксировать, что текущий главный контекст — `frontend first`
- [x] Отделить серверные задачи в другой файл
- [x] Принять правило: сначала рабочее приложение, потом отправка данных на сервер

## 1. Базовый shell и навигация

- [x] Есть `BaseScreen`
- [x] Есть общий mobile shell
- [x] Есть базовая навигация между экранами
- [x] Есть `AppController` как единая точка orchestration
- [x] Есть `AppSnapshot` как единая модель состояния
- [x] Разделить `AppSnapshot` на `prefs / runtime / ui summary`
- [ ] Упростить `AppController`, оставив в нём только orchestration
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

- [x] Есть `SharedPreferences` для snapshot
- [x] Приложение переживает перезапуск на уровне UI-state
- [x] Queue и runtime events вынесены в отдельный store вне `AppSnapshot`
- [x] Добавить отдельную локальную БД
- [x] Разделить `prefs` и `data queue`
- [x] Добавить базовые SQLite tables для `vitals` и `location`
- [ ] Хранить локально devices, vitals queue, location queue, sync state
- [ ] После server ack переводить записи в `uploaded`, а cleanup делать позже отдельной policy
- [ ] Добавить API client mask со stub-реализацией без сервера
- [ ] Оставлять в телефоне только последний summary и короткий operational trail

## 5. Слои получения данных

- [x] Есть 3 адаптера: `L1 / L2 / L3`
- [x] Есть `SyncCoordinator`
- [x] Есть mock connect и mock fetchLatest
- [ ] Убрать debug device catalog из collectors flow
- [ ] Перейти от одного выбранного слоя к supervisor-модели
- [ ] Запускать `L1 + L2` параллельно
- [ ] Держать `L3` только как rooted service layer
- [ ] Перейти с `fetchLatest()` на batch ingest
- [ ] Добавить dedupe и нормализацию samples

Короткий статус:

- acquisition слой в коде пока mock;
- `SyncCoordinator` ещё не supervisor;
- `RuntimeStoreService` пока trail, а не collector queue;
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
- [ ] Реализовать local notifications
- [ ] Реализовать background sync scheduler
- [ ] Реализовать reboot restore для Android
- [ ] Добавить dev-уведомление: приложение поднялось после ребута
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

### Sprint B

- [x] Ввести локальную БД
- [x] Вынести queue/events из UI snapshot в отдельный runtime store
- [x] Добавить базовые SQLite tables для vitals/location
- [ ] Добавить чтение pending batch из SQLite и upload state transitions
- [ ] Добавить API client mask и stub client
- [ ] Перевести экраны на чтение из локального summary

### Sprint C

- [ ] Добавить `CollectorSupervisor`
- [ ] Перевести список устройств на реальные connected devices
- [ ] Включить параллельную работу `L1 + L2`
- [ ] Оставить `L3` под rooted service режим

### Sprint D

- [ ] Добавить notifications
- [ ] Добавить reboot/background flow
- [ ] Подготовить данные к server handoff

## 12. Server handoff boundary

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
- рабочий план продолжения по GPS, upload batch, `ack -> uploaded` и первому живому `Haylou` bridge вынесен в `12_local_db_gps_checklist.md`.

### 2026-04-19

- `02_local_storage.md` приведён к реальному состоянию кода: локальная БД уже есть, но outbox pipeline ещё не доведён;
- в `12_local_db_gps_checklist.md` добавлена прикладная разбивка задач по сервисам и файлам, чтобы следующий шаг можно было брать как implementation backlog;
- текущий фокус остаётся тем же: `GPS auto-policy -> SQLite batch upload -> ack/uploaded -> живой Haylou bridge`.
