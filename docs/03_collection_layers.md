# 03. Задача: три слоя получения данных с часов

## Цель задачи

Сделать систему сбора данных такой, чтобы приложение не зависело от одной модели часов.

Нужная модель:

- L1 работает всегда, если доступен системный health bridge;
- L2 работает всегда, если доступен vendor/BLE слой;
- L3 работает на rooted Android как research/debug слой;
- данные всех слоёв приводятся к одной нормализованной записи.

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
- подсказки по ручному sync для Haylou и iOS-сценария.

Это хороший старт, но пока это не полноценный supervisor.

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

## Что осталось

### Flutter

Главное ограничение сейчас:

- приложение работает с одним выбранным адаптером, а не с параллельной системой слоёв.

Нужно сделать:

- `CollectorSupervisor`
- параллельную активацию `L1 + L2`
- `L3` отдельным debug/research флагом
- нормализацию batched samples вместо одного `fetchLatest()`
- dedupe по sample fingerprint

### web-app / Preview

- явно показывать, что collectors недоступны в web;
- не обещать подключение часов из браузера;
- использовать только server-backed данные.

### Server

- принимать batched payload'ы от любого слоя;
- хранить `source_layer`;
- не смешивать vendor-специфику с доменной моделью.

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
- research/debug;
- чтения внутренних БД companion app.

Не использовать как основной production path.

---

## План следующего этапа

### Шаг 1

Сохранить интерфейс адаптеров, но расширить поток:

- `scan`
- `connect`
- `pullLatestBatch`
- `pullHistoryBatch`
- `getDeviceState`

### Шаг 2

Добавить `CollectorSupervisor`, который:

- знает активные слои;
- запускает их параллельно;
- собирает unified batch;
- передаёт его в ingest service.

### Шаг 3

Сделать политику слоя:

- `L1 always on`
- `L2 always on if available`
- `L3 only when rooted + research`

### Шаг 4

Нормализовать каждую запись до минимального контракта:

- `phone_id`
- `user_id`
- `device_id`
- `metric_type`
- `measured_at`
- `recorded_at_phone`
- `value`
- `unit`
- `source_layer`

### Шаг 5

Отдельно в UI показать:

- какие слои активны;
- какие слои дали данные;
- когда слой молчит;
- когда нужен ручной sync через companion app.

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

