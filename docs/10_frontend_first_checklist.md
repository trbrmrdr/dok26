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
- [ ] Разделить `AppSnapshot` на `prefs / runtime / ui summary`
- [ ] Упростить `AppController`, оставив в нём только orchestration
- [ ] Подготовить shell к нескольким телефонам и нескольким часам

## 2. Подключение устройства и device flow

- [x] Есть `ConnectScreen`
- [x] Есть `DevicesLabScreen`
- [x] Есть выбор источника данных
- [x] Есть подсказки по sync для часов
- [x] Есть verified/debug профиль для `Haylou`
- [x] Есть documented профиль для `Redmi Watch 5`
- [ ] Сделать реальный flow подключения без mock-binding
- [ ] Показать список реально подключённых часов, а не только debug profiles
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
- [ ] Добавить отдельную локальную БД
- [ ] Разделить `prefs` и `data queue`
- [ ] Хранить локально devices, vitals queue, location queue, sync state
- [ ] Добавить удаление записей после server ack
- [ ] Оставлять в телефоне только последний summary и короткий debug-хвост

## 5. Слои получения данных

- [x] Есть 3 адаптера: `L1 / L2 / L3`
- [x] Есть `SyncCoordinator`
- [x] Есть mock connect и mock fetchLatest
- [ ] Перейти от одного выбранного слоя к supervisor-модели
- [ ] Запускать `L1 + L2` параллельно
- [ ] Держать `L3` только как rooted research layer
- [ ] Перейти с `fetchLatest()` на batch ingest
- [ ] Добавить dedupe и нормализацию samples

## 6. Настройки, GPS и policy

- [x] Есть базовые sync settings
- [x] Есть push/geofence/fallback флаги
- [ ] Добавить GPS policy settings:
- [ ] `gps_interval_minutes`
- [ ] `gps_accuracy_target_m`
- [ ] `gps_retry_poor_accuracy_minutes`
- [ ] `gps_min_distance_m`
- [ ] Добавить notification settings:
- [ ] `notify_new_data`
- [ ] `notify_upload_success`
- [ ] `notify_manual_sync_needed`
- [ ] `notify_app_restarted_dev`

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

- [ ] Разделить state на `prefs / runtime / ui summary`
- [ ] Подготовить device runtime model
- [ ] Упростить `AppController`

### Sprint B

- [ ] Ввести локальную БД
- [ ] Добавить queue tables
- [ ] Перевести экраны на чтение из локального summary

### Sprint C

- [ ] Добавить `CollectorSupervisor`
- [ ] Включить параллельную работу `L1 + L2`
- [ ] Оставить `L3` под rooted research

### Sprint D

- [ ] Добавить notifications
- [ ] Добавить reboot/background flow
- [ ] Подготовить данные к server handoff

## 12. Server handoff boundary

В серверный контекст передаём только после завершения frontend-first этапа:

- [ ] минимальные payload'ы готовы
- [ ] локальная очередь готова
- [ ] есть понятный `acked -> delete` flow
- [ ] есть device/user ids на стороне приложения

