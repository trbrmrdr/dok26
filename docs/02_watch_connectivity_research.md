# Исследование подключения часов

## Главный технический вывод

Для твоего продукта критично разделить две зоны:

- `web app`:
  экраны, карточки, список людей, алерты, настройки;
- `native companion`:
  доступ к данным часов, разрешения, фоновая синхронизация, запись сенсоров, отправка на сервер.

Практический вывод:
у web-приложения нет нормального прямого универсального доступа к Apple Watch и Wear OS health data.
Поэтому базовая архитектура должна быть такой:
`watch -> phone native app -> server -> web dashboard`.

## Пути интеграции по экосистемам

### 1. Apple Watch

Нормальный путь:

- Apple Watch пишет данные в Apple Health;
- iPhone companion app читает их через `HealthKit`;
- native iOS app отправляет нормализованные записи на сервер.

Что реально удобно брать в MVP:

- heart rate;
- heart rate variability;
- oxygen saturation;
- sleep и workout summaries;
- route и location через workout route или phone location;
- background delivery для обновлений.

Ограничение:

- нужен `native iOS` слой;
- web напрямую это не прочитает.

### 2. Wear OS / Android-часы

Есть два полезных слоя:

- `Health Services on Wear OS`:
  ближе к данным с часов и background monitoring;
- `Health Connect`:
  агрегатор health-данных на Android.

Практический путь для MVP:

- часы -> Android app;
- app получает данные через Health Services и/или Health Connect;
- app шлёт батчи на сервер.

Что удобно брать:

- heart rate;
- heart rate variability;
- steps;
- sleep;
- workouts;
- oxygen saturation, если устройство и источник это реально дают.

### 3. Garmin / Fitbit / похожие экосистемы

Тут путь зависит от вендора сильнее всего.

Обычно варианты такие:

- vendor cloud API после OAuth и approval;
- собственный watch SDK/app;
- чтение истории на устройстве или в companion app;
- иногда часть данных доступна только партнёрам.

Практический вывод:

- сервер надо делать `source-agnostic`;
- интеграцию по каждому vendor делать отдельным адаптером;
- нельзя проектировать сервер только под Apple и Android паттерн.

## Приоритет датчиков для MVP

### Уровень 1

- `heart_rate_bpm`
- `location`
- `device_online`
- `last_sync_at`
- `battery_pct`
- `manual_sos`

### Уровень 2

- `spo2_pct`
- `heart_rate_variability_ms`
- `steps`
- `sleep_session`
- `fall_event`

### Уровень 3

- `respiratory_rate`
- `skin_temperature_c`
- `stress_index`
- `workout_session`
- vendor-specific metrics

## Модели синхронизации

### Модель A. Push из phone app

Лучший вариант для MVP.

- native app читает новые данные;
- складывает их в локальную очередь;
- отправляет батчами на сервер;
- сервер отвечает cursor и dedup result.

Плюсы:

- простой контроль;
- меньше внешних зависимостей;
- удобно для offline и retry.

### Модель B. Pull из vendor cloud

Нужна для части вендоров.

- пользователь даёт OAuth;
- сервер периодически тянет данные из vendor API;
- сервер пишет нормализованные samples.

Плюсы:

- не нужен постоянный mobile uplink.

Минусы:

- зависит от approval;
- разные rate limits;
- сложнее тестировать.

### Модель C. Гибрид

Реалистичная целевая модель:

- Apple и Android: push from companion app;
- Garmin и Fitbit-like: cloud pull where available;
- всё сходится в единый ingestion contract.

## Рекомендуемая стратегия интеграции для MVP

1. Делать `source-neutral server`.
2. Первый native bridge планировать как `Flutter shell + platform channels`.
3. На старте предусмотреть три source type:
   - `healthkit`
   - `health_connect`
   - `vendor_cloud`
4. Синхронизировать не всё подряд, а только:
   - vitals summary;
   - heart rate samples;
   - location snapshots;
   - SOS, fall и manual alerts.

## Что меняет точный список устройств

Сейчас не хватает одного критичного входа:
`точные модели трёх часов`.

Именно от них зависит:

- можно ли читать `raw heart rate`;
- есть ли `spo2`;
- есть ли `background sync`;
- есть ли официальный server API;
- нужна ли partner approval.

## Официальные источники

- Android Health Connect:
  [Get started](https://developer.android.com/health-and-fitness/health-connect/get-started)
- Android Health Connect data types:
  [Data types](https://developer.android.com/health-and-fitness/health-connect/data-types)
- Wear OS Health Services:
  [Health Services on Wear OS](https://developer.android.com/health-and-fitness/health-services)
- Garmin Connect IQ sensor history:
  [Toybox.SensorHistory](https://developer.garmin.com/connect-iq/api-docs/Toybox/SensorHistory.html)
- Fitbit intraday heart rate:
  [Get Heart Rate Intraday by Date Range](https://dev.fitbit.com/build/reference/web-api/intraday/get-heartrate-intraday-by-date-range/)

