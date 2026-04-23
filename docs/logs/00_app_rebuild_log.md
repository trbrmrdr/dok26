# App Rebuild Log

Этот файл ведётся как главный рабочий чеклист по перестройке `app/` под новую архитектуру.

Правила:

- `[x]` — сделано
- `[ ]` — не сделано
- если пункт начат, но не завершён, он остаётся `[ ]`, а состояние пишется текстом ниже
- новые задачи добавляются сюда, а не в старые аналитические `md`

## 1. Зафиксированные решения

- [x] Архитектура приложения переведена на слои со статическими фасадами
- [x] Зафиксировано правило: один слой не равен одному файлу
- [x] Зафиксировано правило: каждый слой может иметь внутренние sub-классы и helper-классы
- [x] Зафиксировано правило: нет одного глобального управляющего класса на всё приложение
- [x] Зафиксировано правило: `Policy` не выделяется в отдельный общий слой
- [x] Зафиксировано правило: отдельный `ScreenSnapshotLayer` не вводим
- [x] Зафиксировано правило: отдельный универсальный `EventLogLayer` не вводим
- [x] Зафиксировано правило: foreground и background должны работать через единое ядро данных
- [x] Зафиксировано правило: UI — только отображение данных и вызов методов слоя
- [x] Зафиксировано правило: время выносится в helper

## 2. Документация

- [x] Созданы новые app-rules в `docs/rules/`
- [x] `docs/README.md` переведён на новый набор правил
- [x] Старая app-документация с прошлой архитектурой удалена
- [ ] Добавить короткую схему целевой структуры папок `app/lib/`
- [ ] Добавить короткую схему целевых экранов с mapping старых экранов в новые

## 3. Целевые слои

- [x] `PermissionsLayer`
- [x] `NotificationsLayer`
- [x] `StorageLayer`
- [x] `WatchLayer`
- [x] `GpsLayer`
- [x] `BootLayer`
- [x] `ProfileLayer`
- [x] `TimeHelper`
- [ ] Общее data-core для foreground/background

## 4. StorageLayer

- [x] Выделить `StorageLayer` как отдельный статический facade
- [x] Вынести `SharedPreferences` работу в отдельный внутренний sub-class
- [x] Вынести `SQLite` backend в отдельный внутренний sub-class
- [x] Разделить storage на внутренние зоны:
  - `PrefsStore`
  - `VitalsStore`
  - `GpsStore`
  - `DeviceStore`
- [ ] Убрать прямую зависимость экранов от текущего `AppController` для чтения storage-данных
- [x] Сохранить только реально нужные длинные данные в `SQLite`

### Текущее решение по SQLite

- хранить только длинные и реально нужные данные
- базовые таблицы на текущем этапе:
  - `vital_samples`
  - `metric_samples`
  - `location_samples`
  - `device_state_samples`
- [x] Добавить отдельное расширяемое хранение для `steps` и других metric samples из `Health Connect` / vendor companion flows
- [x] Не пытаться складывать `steps / calories` в старую модель `vital_samples`, где сейчас есть только `pulse / spo2 / battery`
- [x] `Calories` можно читать в runtime, но не дублировать в storage, если они вычислимы и не нужны как отдельная длинная история

## 5. PermissionsLayer

- [x] Выделить `PermissionsLayer` как отдельный статический facade
- [x] Вынести проверку разрешений из `AppController`
- [x] Вынести запрос разрешений из `AppController`
- [x] Вынести explain-логику для пользователя в слой разрешений
- [ ] Вынести open settings / bluetooth / location actions в слой разрешений
- [x] Перевести `Permission Center` на вызовы через `PermissionsLayer`

## 6. NotificationsLayer

- [x] Выделить `NotificationsLayer` как отдельный статический facade
- [x] Вынести preview local notifications в слой уведомлений
- [x] Вынести боевую отправку local notifications в слой уведомлений
- [x] Вынести marks / anti-spam / repeat-check в слой уведомлений
- [x] Убрать notification-логику из `AppController`

## 7. GpsLayer

- [x] Выделить `GpsLayer` как отдельный статический facade
- [x] Вынести one-shot capture в слой GPS
- [x] Вынести scheduler / retry / accuracy policy в слой GPS
- [x] Вынести GPS validation и min-distance check в слой GPS
- [x] Вынести GPS debug/helper методы в слой GPS
- [ ] Перевести экран `GPS` на прямую работу через `GpsLayer`

## 8. WatchLayer

- [x] Выделить `WatchLayer` как отдельный статический facade
- [x] Вынести scan logic в слой часов
- [x] Вынести pair logic в слой часов
- [x] Вынести BLE session и GATT inventory в слой часов
- [x] Вынести `L1/L2/L3` collectors внутрь слоя часов
- [x] Вынести sync-now логику в слой часов
- [x] Вынести watch debug/helper методы в слой часов
- [x] Убрать device/runtime-логику из `AppController`
- [x] Убрать phone body sensor из обычного watch-sync пути
- [x] Оставить phone body sensor только как debug-path, а не как production-источник метрик часов

## 9. BootLayer

- [x] Выделить `BootLayer` как отдельный статический facade
- [x] Вынести recovery after boot в слой автозапуска
- [x] Вынести runtime foreground service bridge в слой автозапуска
- [x] Вынести heartbeat/runtime status в слой автозапуска
- [x] Убрать boot/runtime orchestration из `AppController`

## 10. ProfileLayer

- [x] Выделить `ProfileLayer` как отдельный статический facade
- [x] Вынести profile form и user settings в слой профиля
- [x] Вынести release-настройки профиля из старого `ProfileScreen`
- [x] Подготовить единый экран `Профиль`

## 11. TimeHelper

- [x] Создать единый helper времени
- [x] Вынести stale-check туда
- [x] Вынести format timestamp туда
- [x] Вынести next-run calculation туда
- [ ] Убрать размазанный `DateTime.now()` из ключевой runtime-логики

## 12. Общее data-core

- [x] Выделить общее ядро данных для foreground/background
- [ ] Убрать дублирование между UI runtime и headless runtime
- [ ] Перевести GPS путь на общее ядро
- [x] Перевести Watch sync путь на общее ядро
- [ ] Перевести storage writes/read path на общее ядро
- [x] Добавить защиту от stale `headless` runtime heartbeat, чтобы UI не отключал свой сбор при мёртвом service
- [x] Добавить foreground polling часов, когда `headless` runtime не владеет сбором

## 13. AppController

- [ ] Перестать использовать `AppController` как главный центр всей системы
- [ ] Свести `AppController` к тонкой UI-обвязке или transitional orchestration
- [x] Убрать из `AppController` GPS бизнес-логику
- [x] Убрать из `AppController` permissions бизнес-логику
- [x] Убрать из `AppController` watch/runtime бизнес-логику
- [x] Убрать из `AppController` notifications бизнес-логику

## 14. Новая экранная схема

- [x] Оставить только 4 главных таба:
  - `Профиль`
  - `Данные`
  - `Часы`
  - `GPS`
- [x] Сделать `tab bar` единственной главной навигацией текущего этапа
- [x] Переделать navigation под 4 таба
- [x] Убрать старый главный product flow

### Старые экраны, которые нужно убрать из главного flow

- [x] `Старт`
- [x] `Подключение`
- [x] `Устройства`
- [x] `Монитор`
- [x] `Настройки` как отдельный экран
- [x] `Люди`
- [x] `Карточка`

## 15. Экран Профиль

- [x] Собрать один release-экран `Профиль`
- [x] Перенести туда profile settings
- [x] Перенести туда contact / связь
- [x] Перенести туда notification settings
- [x] Перенести туда permission summary
- [x] Перенести туда sync timing
- [x] Перенести туда GPS accuracy/timing настройки, относящиеся к пользователю
- [x] Оставить частоту синхронизации в `Профиль`
- [x] Убрать внутренние box-in-box блоки
- [x] Сделать обычный Android-screen с одним основным отступом
- [x] Сделать full-width строки и full-width переключатели уведомлений
- [x] Сделать разворачиваемые секции вместо тяжёлых вложенных экранов
- [x] Упростить `Профиль` + старые расширенные настройки до одного экрана
- [x] Убрать из `Профиль` debug-данные базы
- [x] Перенести информацию по базе из старых расширенных настроек в `Данные`
- [x] Перенести ручной GPS debug/action из старых расширенных настроек в `GPS`
- [x] Упростить layout под full-width Android style

## 16. Экран Данные

- [x] Создать экран `Данные`
- [x] Сделать `Данные` отдельным debug/storage табом
- [x] Показать summary по `SQLite`
- [x] Показать данные по разделам, а не одной общей свалкой
- [x] Показать последние vitals
- [x] Показать последние GPS записи
- [x] Показать последние device state записи
- [x] Показать сохранённую базу и то, что реально лежит в storage
- [x] Показать статистику по данным
- [x] Показать графики/индикаторы того, что происходит в системе хранения
- [x] Перенести сюда очистку локальных данных
- [x] Держать здесь функции работы с данными и базой
- [x] Добавить debug UI по storage-слою

## 17. Экран Часы

- [x] Создать экран `Часы`
- [x] Показать компактный список реальных часов
- [x] Сделать экран `Часы` основным debug-tab для watch/runtime слоя
- [x] Добавить путь добавления часов
- [x] Зафиксировать сценарий добавления часов:
  - либо через системный/вендорный companion flow
  - либо через Health Layer / system source
  - не строить дорогой кастомный add-flow без необходимости
- [x] Сделать раскрытие карточки часов
- [x] При выборе часов раскрывать блок прямо в экране, без лишнего перехода
- [x] Показать когда и какие данные были получены от часов
- [x] Показать графики и метрики часов
- [x] Показать статус sync
- [x] Показать проблемы подключения
- [x] Показать связь/логи часов в виде понятного debug-блока
- [x] Показать debug UI по `L1/L2/L3`
- [ ] Добавить понятный Android flow для `Health Connect`:
  - показать, найден ли он в системе
  - показать, выданы ли права нашему приложению
  - показать, что `Mi Fitness` должен выгружать данные именно туда
  - показать, когда наш bridge реально прочитал `steps / calories / pulse / SpO2`

## 18. Экран GPS

- [x] Создать экран `GPS`
- [x] Сделать экран `GPS` отдельным debug-tab только для GPS слоя
- [x] Показать timeline координат по времени
- [x] Показать график получения координат по времени
- [x] Показать качество и точность
- [x] Показать последнее получение
- [x] Показать policy state
- [x] Показать состояние системы GPS и когда именно точка была получена
- [x] Показать retry state
- [x] Добавить force capture
- [x] Добавить debug UI по GPS-слою

## 19. UI style

- [x] Уйти от сумбурного boxed UI
- [x] Перейти на full-width Android-style layout
- [x] Использовать раскрытие/сворачивание только там, где это реально нужно
- [x] Не строить release UI вокруг debug-карточек
- [x] Держать debug UI внутри экранов слоя, а не в отдельных основных экранах
- [x] Сделать контентный скролл от top app area до bottom bar без лишних внутренних контейнеров
- [x] Разделить release UI и debug UI:
  - `Профиль` готовим как release-friendly экран
  - `Данные`, `Часы`, `GPS` оставляем как debug-first экраны текущего этапа
- [x] Сделать in-app нижний popup над bottom bar для системных обновлений часов и GPS

## 20. Технические проверки

- [ ] Проверить, что старые экраны больше не являются центром навигации
- [ ] Проверить, что UI не ходит в native/platform напрямую
- [ ] Проверить, что foreground и background используют одно data-core
- [ ] Проверить, что `AppController` больше не является монолитом
- [ ] Проверить, что каждый слой имеет понятный статический API

## 21. Android Health Connect / Mi Fitness

- [x] Подтверждено, что `Mi Fitness` на Android официально заявляет sync в `Google Health Connect`
- [x] Подтверждено, что текущий Android `health layer` в проекте не читает `Health Connect`
- [x] Подтверждено, что текущий Android `health layer` сейчас читает только phone body sensor path
- [x] Подтверждено, что для `Mi Fitness` в проекте описан только iOS `Apple Health / HealthKit` сценарий
- [x] Добавить реальный Android `Health Connect bridge`
- [x] Добавить runtime permission flow для `android.health_connect`
- [x] Добавить прямой переход в `Health Connect` manage access / settings
- [x] Добавить чтение `HeartRateRecord`
- [x] Добавить чтение `OxygenSaturationRecord`
- [x] Добавить чтение `StepsRecord`
- [x] Добавить чтение `TotalCaloriesBurnedRecord` и/или `ActiveCaloriesBurnedRecord`
- [x] Добавить source attribution: откуда пришли данные, например `Mi Fitness`
- [x] Расширить debug UI так, чтобы было видно:
  - данные есть в `Health Connect` или нет
  - права выданы или нет
  - наш bridge прочитал записи или нет
  - проблема в companion app, в `Health Connect` или в нашем коде
- [x] Не строить production-архитектуру на root-доступе и чтении приватной базы `Mi Fitness`
- [x] Root использовать только как локальный debug-инструмент для исследования vendor app, а не как основной путь продукта

## 22. Текущий статус

- Архитектурные решения зафиксированы
- Старые app-`md` удалены
- Новый рабочий лог создан
- `WatchLayer` вынесен в отдельный статический слой
- `GpsLayer` вынесен в отдельный статический слой
- `PermissionsLayer` вынесен в отдельный статический слой
- `NotificationsLayer` вынесен в отдельный статический слой
- `StorageLayer` вынесен в отдельный статический слой
- `BootLayer` вынесен в отдельный статический слой
- `ProfileLayer` вынесен в отдельный статический слой
- `TimeHelper` подключён к stale-check / format / next-run
- Общий `RuntimeDataCore` вынесен для shared collector path между foreground и headless runtime
- Обычный watch-sync больше не использует phone heart-rate sensor
- Phone body sensor оставлен только как debug-path
- Нижний in-app popup над bottom bar показывает обновление часов и GPS
- `headless` runtime теперь считается активным только при свежем heartbeat
- Если `headless` runtime stale/off, UI снова сам крутит GPS policy и polling часов
- Android `Health Connect bridge` подключён в foreground и headless runtime path
- `PermissionsLayer` и `WatchScreen` умеют запрашивать `android.health_connect` и открывать `Health Connect / Manage access`
- `Health Connect` runtime теперь читает `heart rate / SpO2 / steps / calories` и передаёт source attribution
- Для `Health Connect` поднят `minSdk 26`
- После этапа `NotificationsLayer` `flutter analyze` зелёный
- После этапа `StorageLayer` `flutter analyze` зелёный
- После этапа `BootLayer` `flutter analyze` зелёный
- После этапа `TimeHelper` `flutter analyze` зелёный
- После этапа `ProfileLayer` `flutter analyze` зелёный
- После этапа `GPS retry state` `flutter analyze` зелёный
- После этапа `Health Connect bridge` `flutter analyze` зелёный
- После этапа `Health Connect bridge` `:app:assembleDebug` зелёный
- `AppController` начал превращаться в transitional orchestration
- Новый `tab bar` и 4 основные экрана уже собраны
- Есть рабочий debug UI для `Данные / Часы / GPS`

## 23. Рабочий лог

### 2026-04-22

- [x] Зафиксированы app-rules в `docs/rules/`
- [x] Удалена старая app-документация
- [x] Создан единый рабочий чеклист перестройки приложения
- [x] Вынесен `WatchLayer` и подключён через bridge в `AppController`
- [x] После этапа `WatchLayer` проект проходит `flutter analyze`
- [x] Вынесен `GpsLayer` и подключён через bridge в `AppControllerRuntime`
- [x] После этапа `GpsLayer` проект проходит `flutter analyze`
- [x] Вынесен `PermissionsLayer` и подключён через bridge в `AppController`
- [x] После этапа `PermissionsLayer` проект проходит `flutter analyze`
- [x] Собран новый 4-tab UI для `Профиль / Данные / Часы / GPS`
- [x] После этапа UI проект проходит `flutter analyze`
- [ ] Следующий шаг: вынести `NotificationsLayer` или `StorageLayer`
- [x] Подтверждено, что `Mi Fitness` на Android синхронизирует данные в `Health Connect`, а не напрямую в наше приложение
- [x] Подтверждено, что текущий Android `L1` в проекте — это phone heart-rate sensor, а не `Health Connect`
- [x] Подтверждено, что в текущей модели `SQLite` нет отдельного хранения для `steps / calories`
- [x] Убран phone heart-rate sensor из обычного Android watch-sync пути
- [x] In-app flash перенесён вниз и теперь работает как popup над bottom bar
- [x] Добавлена stale-heartbeat защита для `headless` runtime
- [x] Добавлен foreground auto-refresh часов при неактивном/stale `headless` runtime
- [x] Добавлен реальный Android `Health Connect bridge` в `MainActivity` и `RuntimeForegroundService`
- [x] Добавлен Flutter runtime/permission flow для `android.health_connect`
- [x] `WatchScreen` теперь показывает status, missing permissions, source и action-кнопки `дать доступ / открыть Health Connect / manage access`
- [x] `Health Connect` bridge читает `HeartRateRecord`, `OxygenSaturationRecord`, `StepsRecord`, `ActiveCaloriesBurnedRecord`, `TotalCaloriesBurnedRecord`
- [x] `metric_samples` используются для расширяемых метрик, `calories` не дублируются в локальном storage
- [x] После этапа `Health Connect` проект проходит `flutter analyze`
- [x] Удалены legacy screen-файлы `home/connect/devices_lab/monitor/medical_card/settings/wards`
- [x] `AppRoutes`, `AppRoot` и нижняя навигация очищены от старых route alias под прежний UI
- [x] После этапа `Health Connect` Android проект проходит `./gradlew :app:assembleDebug`
- [ ] Следующий шаг: проверить на реальном Android + `Mi Fitness`, что данные действительно приходят в `Health Connect` и видны в нашем UI
