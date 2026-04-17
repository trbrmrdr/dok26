# 03. Слои сбора данных

## Что уже есть в коде

Текущий слой сбора реализован через:

- `core/sync/connector_adapter.dart`
- `core/sync/sync_coordinator.dart`

Сейчас есть 3 адаптера:

- `HealthLayerAdapter`
- `VendorSdkAdapter`
- `InternalCompanionAdapter`

Их текущая роль:

- L1 — Health Connect / HealthKit
- L2 — Vendor SDK / BLE
- L3 — Internal companion / rooted research

## Что уже сделано

- единый интерфейс `connect()` и `fetchLatest()`
- единая нормализованная структура `ConnectorSyncPayload`
- выбор активного адаптера в UI
- device lab c подсказками по каждому типу часов

## Главное ограничение сейчас

Сейчас приложение работает только с одним выбранным адаптером.

Для MVP этого мало.

## Целевая модель

Нужен `CollectorSupervisor`, который умеет запускать слои параллельно:

- L1 всегда, если доступен системный health bridge
- L2 всегда, если доступен vendor/BLE канал
- L3 только если rooted device и research mode включён

## Роль каждого слоя

### L1. Health layer

Берёт:

- пульс
- шаги
- сон
- SpO2
- часть тренировок

Плюс:

- системный API
- устойчивее между разными моделями часов

### L2. Vendor / BLE

Берёт:

- pairing
- battery
- live measurement
- более свежие данные
- ручной запуск измерения

### L3. Root / internal companion

Берёт:

- локальные БД companion app
- внутренние кэши и debug-данные

Использование:

- только rooted Android
- только research/debug
- не основной production path

## Правило нормализации

Любой collector должен отдавать одинаковую запись:

- кто пользователь
- какой телефон
- какие часы
- какой слой источника
- какой тип метрики
- когда измерено
- когда получено телефоном
- значение

## Что делать следующим этапом

- заменить `fetchLatest()` на batched ingest;
- добавить dedupe по fingerprint sample;
- агрегировать L1 + L2 вместе;
- включать L3 отдельно флагом `research_root_enabled`.

