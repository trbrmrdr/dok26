# 03. Задача: три слоя получения данных с часов

## Цель задачи

Сделать систему сбора данных такой, чтобы приложение не зависело от одной модели часов.

Нужная модель:

- L1 работает всегда, если доступен системный health bridge;
- L2 работает всегда, если доступен vendor/BLE слой;
- L3 работает на rooted Android как research/service слой, но не как основной UI-источник;
- данные всех слоёв приводятся к одной нормализованной записи.

---

## Снимок состояния перед продолжением

Состояние на `2026-04-18`.

Это аналитический документ по текущему коду.
Здесь фиксируем не целевую архитектуру, а разницу между тем, что уже реально есть, и тем, что ещё только должно появиться.

---

## Что уже есть

### Flutter

Файлы:

- `app/lib/core/sync/connector_adapter.dart`
- `app/lib/core/sync/sync_coordinator.dart`
- `app/lib/core/services/device_lab_service.dart`
- `app/lib/core/models/device_debug.dart`

Уже реализованы 3 адаптера:

- `HealthLayerAdapter`
- `VendorSdkAdapter`
- `InternalCompanionAdapter`

Что уже сделано:

- единый интерфейс `connect()` и `fetchLatest()`;
- единый `ConnectorSyncPayload`;
- выбор адаптера в UI;
- device lab с описанием часов и route данных;
- settings UI уже содержит базовую policy-настройку частоты sync, GPS retry и точности;
- runtime store уже принимает локальный queue/ack trail после sync;
- подсказки по ручному sync для Haylou и iOS-сценария.

Это хороший старт, но пока это не полноценный supervisor.

Что важно уточнить:

- `connect()` пока не делает реальный device discovery;
- `fetchLatest()` пока возвращает один агрегированный snapshot, а не batch samples;
- `RuntimeStoreService` пока не collector queue, а служебный operational trail в `SharedPreferences`;
- product flow всё ещё завязан на `DeviceLabService` и debug catalog;
- реального `GPS collector` пока нет, хотя policy под него уже заведена.

### web-app / Preview

На стороне web-app:

- collectors не живут;
- pairing и BLE не выполняются;
- web нужен только для reference UI и later server dashboard.

### Server

На стороне server collectors тоже не живут.

Сервер должен:

- принимать нормализованные данные;
- не знать, из какого vendor SDK они пришли на уровне бизнес-логики;
- различать только `source_layer` и `source_type`.

---

## Главные ограничения сейчас

- приложение работает с одним выбранным адаптером, а не с параллельной системой слоёв;
- `fetchLatest()` возвращает один агрегированный snapshot, а не batch samples;
- список часов и часть графиков ещё завязаны на debug-модели;
- `RuntimeStoreService` пока operational trail, а не collector queue;
- web не может быть collector-средой;
- сервер пока должен только принимать нормализованные данные, а не жить vendor-логикой.

Главный вывод:

- acquisition stack сейчас существует как `mock-contract`, а не как production pipeline.

---

## Правила работы с этой задачей

### L1. Health layer

Использовать для:

- pulse
- steps
- sleep
- SpO2
- части workouts

Сильная сторона:

- системный и наиболее переносимый канал.

### L2. Vendor / BLE

Использовать для:

- pairing
- battery
- live measurement
- свежие данные по запросу
- ручной запуск измерения

Сильная сторона:

- более живой realtime и связь с конкретными часами.

### L3. Root / internal companion

Использовать только для:

- rooted Android;
- research/service;
- чтения внутренних БД companion app.

Не использовать как основной production path.

---

## Что делаем дальше

Работа по этапу 5 здесь сводится к 4 блокам:

### Блок 1. Контракт collector layer

- `scan`
- `listConnectedDevices`
- `connect`
- `getDeviceState`
- `pullLatestBatch`
- `pullHistoryBatch`

### Блок 2. Supervisor

- `CollectorSupervisor`
- параллельная работа `L1 + L2`
- `L3` только при `rooted + research`

### Блок 3. Убрать debug из product flow

- реальные connected devices вместо debug catalog
- `DeviceLabService` оставить только для research/debug
- честный empty state, если реальных данных нет

### Блок 4. Нормализация и handoff

- единый sample contract
- dedupe по fingerprint
- handoff в ingest/outbox
- UI показывает слой, источник и stale/manual sync status

---

## Прогон и проверка

Для текущего состояния этой задачи прогоняем:

- `flutter analyze`
- `flutter test`
- `flutter build web`

Примечание:

- collectors пока mock/debug;
- реальная интеграция Health Connect / HealthKit / BLE будет следующим этапом;
- server и web-app в этой задаче только фиксируют контракты и ограничения.

## Короткий итог

Готово:

- 3 логических слоя уже выделены;
- в коде есть адаптеры и coordinator;
- policy-поля уже заведены;
- queue/ack trail уже появился.

Не готово:

- реальный acquisition pipeline;
- supervisor-модель;
- batch ingest;
- реальные devices;
- нормализованные samples.

Следующий шаг:

- продолжать этап 5 только через контракт collector layer и `CollectorSupervisor`.
