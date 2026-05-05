# Xiaomi / Mi Fitness route

## Подтверждённый путь

Для Xiaomi/Redmi часов на Android сейчас подтверждён такой route:

```text
часы -> Mi Fitness / com.xiaomi.wearable -> Android Health Connect -> Watch Guard Health Layer -> local outbox -> /api/mobile/health/chunks
```

Этот route проверен на `Redmi Note 8T / 147734e1` с `Redmi Watch 5 Active`.

## Подтверждённые факты на телефоне

- Mi Fitness package: `com.xiaomi.wearable`
- Mi Fitness version на тестовом телефоне: `3.53.1i`
- Часы в базе Mi Fitness: `Redmi Watch 5 Active`
- BLE-адрес часов, увиденный research tools: `04:DA:28:B8:10:D7`
- Health Connect содержит Mi Fitness records для HR, SpO2, steps и calories.
- Watch Guard успешно прочитал Health Connect pulse sample от Mi Fitness:
  - время измерения: `2026-05-02T16:55:00Z`
  - pulse: `68`
  - source package: `com.xiaomi.wearable`
  - source label: `Mi Fitness`
  - source adapter: `android_health_background`
  - запись uploaded как health chunk.

## Решение по adapter в приложении

- Сейчас использовать `health_layer` как основной adapter для Xiaomi/Redmi часов на Android.
- Не считать Mi Fitness pairing нашей обязанностью. Mi Fitness владеет Xiaomi watch pairing и transport.
- Watch Guard читает нормализованные health data через Health Connect.
- Generic BLE search/add не является Xiaomi user flow и не показывается в Watch UI.
- Отдельно держать `xiaomi_wearable_sdk` как будущий direct Xiaomi watch/app SDK bridge.

## Уточнение про cloud

`Cloud` в ранних заметках означал Xiaomi Health Cloud: partner/OAuth API, где приложение работает с Xiaomi account data sources и datasets. Это не цель этой задачи.

Текущее решение:

- не делаем Xiaomi cloud storage integration;
- не делаем Xiaomi profile/account data flow в Watch Guard;
- не делаем OAuth-based cloud dataset bridge;
- не делаем production-зависимость от `/data/data/com.xiaomi.wearable`;
- root используется только для исследования Redmi и понимания, что локально сделали Mi Fitness / Health Connect.

Документы Xiaomi cloud оставлены только как отвергнутый research context: они показали, что публичный Xiaomi health API является partner/cloud продуктом, а не локальным watch/app SDK bridge, который нам нужен.

## Статус Xiaomi SDK

Рабочего Xiaomi watch/app SDK bridge в приложении пока нет. В приложении есть отдельный `xiaomi_wearable_sdk` source adapter placeholder, чтобы UI/storage отличали будущий direct Xiaomi SDK path от Health Connect.

На 2026-05-03 найдено официальное не-cloud направление Xiaomi:

- Xiaomi Vela JS App docs описывают watch-side Quick App для wearable devices.
- `@system.interconnect` даёт watch app связь с paired mobile app: `getReadyState`, `diagnosis`, `send`, `onmessage`, `onopen`, `onclose`, `onerror`.
- Официальный PDF `Xiaomi Wear Third-Party App Capability Open Interface Documentation` описывает Android-side API:
  - `Wearable.getNodeApi(context)` / `getConnectedNodes`;
  - `Wearable.getAuthApi(context)` / permission check/request;
  - device status query/subscribe: connection, battery, charging, wearing, sleep;
  - `Wearable.getMessageApi(context)` / app-to-watch messages;
  - `Wearable.getNotifyApi(context)` / watch notifications;
  - `Wearable.getServiceApi(context)` / service connection listener.
- Это не Xiaomi cloud/profile/OAuth path. Это локальная связка phone app <-> Mi Fitness / Xiaomi Wear service <-> watch app.
- Ограничение: Vela interconnect требует совпадения package name и подписи Android app и watch Quick App.
- Ограничение: публичный PDF не показывает API чтения historical HR/SpO2/steps из Mi Fitness. Для health data baseline остаётся Health Connect, пока не найден расширенный health SDK или пока не сделан собственный watch app, который сам отправляет данные на телефон.
- Риск по конкретным часам: официальные страницы Xiaomi для REDMI Watch 5 говорят, что third-party app download не поддерживается. Для `Redmi Watch 5 Active` нужно проверить на живом устройстве, есть ли Mi Fitness debug / Third-Party Apps / RPK install path и совместимость с Vela Quick App.

Установленный Mi Fitness показывает внутренние health-provider components, но provider permission имеет signature/privileged protection. Это не usable path для обычного стороннего APK.

Проверенные research details:

- Mi Fitness объявляет `com.xiaomi.wearable.permission.health_provider` с protection `preinstalled|privileged|signature`.
- `com.xiaomi.wearable.provider.device` exported, но обычный `content query` не вернул rows на rooted test phone.
- Production code не должен зависеть от private Mi Fitness database reads.
- Mi Fitness запрашивает Health Connect write permissions для heart rate, SpO2, steps, calories, exercise, sleep, distance и связанных activity data.

## Source adapter IDs

Используем отдельные source adapter ids, чтобы UI, storage и upload показывали источник каждого значения:

- `android_health_layer`: Android Health Connect read. Проверено для Mi Fitness pulse на Redmi.
- `android_health_background`: Android Health Connect background read. Проверено для Mi Fitness pulse upload.
- `xiaomi_wearable_sdk`: будущий direct Xiaomi watch/app SDK bridge. Не cloud, не profile, не root.
- `haylou_fitcloud_sdk`: Haylou/FitCloud SDK route. Держать отдельно и не ломать при изменении Xiaomi.
- `zepp_app_sdk`: Zepp App SDK route. Держать отдельно и не ломать при изменении Xiaomi.
- `xiaomi_mi_fitness_root_research`: debug-only/root-only исследование локальной базы/providers Mi Fitness. Never production.

Не схлопывать эти источники в `health_layer` или `vendor_sdk` в persisted samples. `sourceAdapterId`, `sourcePackageName`, `sourceLabel`, measurement timestamp и read timestamp должны оставаться видимыми отдельно.

## Планируемые Xiaomi layers

Целевой runtime order для Xiaomi/Redmi часов:

```text
L2 direct Xiaomi watch/app SDK, когда появится реальный SDK bridge
  -> xiaomi_wearable_sdk
L1 system health fallback
  -> android_health_layer / Health Connect / com.xiaomi.wearable
Root research only
  -> xiaomi_mi_fitness_root_research
```

Приложение не должно просить пользователя pair Xiaomi часы через Watch Guard. Pairing и transport остаются внутри Mi Fitness. Watch Guard UI должен показывать: установлен ли Mi Fitness, найдены ли Xiaomi часы через system/root diagnostics, есть ли Mi Fitness rows в Health Connect, и настроен ли будущий Xiaomi Wearable SDK layer.

## План работ

1. Держать подтверждённый Health Connect path как baseline и явно показать его в UI.
2. Health Connect спрашивать всегда, если он включён и доступен; будущий Xiaomi Wearable SDK/API спрашивать дополнительно, а не вместо Health Connect.
3. Держать Xiaomi видимым отдельной карточкой `Xiaomi Wearable SDK`, но помечать как unavailable, пока нет реального watch/app SDK bridge.
4. Вместо production-facing scan/add controls показывать source status cards:
   - Health Connect;
   - Xiaomi Wearable SDK;
   - Haylou/FitCloud SDK;
   - Zepp App SDK.
5. Добавить Xiaomi source diagnostics:
   - Mi Fitness installed/version;
   - detected watch model из safe system/root diagnostics;
   - Health Connect permissions для Watch Guard;
   - Mi Fitness write presence в Health Connect;
   - last value по каждому data type с source adapter и source package;
   - Xiaomi Wearable SDK configured/granted/last read state.
6. Строить `XiaomiWearableBridge` только после нахождения реального local/official Xiaomi watch SDK:
   - проверить официальный Xiaomi Wear/Vela Android SDK artifact или demo;
   - проверить наличие `Wearable.*Api` классов в Mi Fitness / доступных SDK-библиотеках;
   - проверить, может ли `Redmi Watch 5 Active` установить тестовый watch Quick App через Mi Fitness debug;
   - собрать минимальный native Android probe behind feature flag;
   - native Android bridge behind feature flag;
   - Dart collector method для Xiaomi Wearable SDK metrics;
   - `WatchLayer` route для Xiaomi devices: Health Connect всегда + Xiaomi SDK/API layer, если он реально доступен;
   - persisted samples используют `sourceAdapterId=xiaomi_wearable_sdk`.
7. Проверять на rooted Redmi без превращения root в runtime dependency:
   - snapshots before/after Mi Fitness watch sync;
   - сравнение Health Connect row deltas;
   - Mi Fitness foreground/background state;
   - logs на предмет supported local SDK/IPC hints;
   - secrets/tokens не копировать в docs или app code.

## Acceptance для Xiaomi support

- UI показывает отдельные source cards для `Health Connect`, `Xiaomi Wearable SDK`, `Haylou/FitCloud SDK`, `Zepp App SDK`.
- Сохранённый pulse sample явно показывает, пришёл ли он из `xiaomi_wearable_sdk` или `android_health_layer` / `android_health_background`.
- Если Xiaomi Wearable SDK unavailable, UI объясняет, что активен Health Connect, и показывает последнюю Mi Fitness row.
- Xiaomi watch pairing/addition не показывается как обязательный Watch Guard flow.
- Для работы приложения не нужен Xiaomi cloud/profile path.

## Пользовательский flow

1. Pair и sync часов внутри Mi Fitness.
2. Включить Mi Fitness write access в Health Connect для heart rate, SpO2 и steps.
3. Включить Watch Guard read access в Health Connect для heart rate, SpO2 и steps.
4. Запустить `Health sync` в Watch Guard.
5. Проверить, что Watch screen показывает source `Mi Fitness` и строку `Pulse` в latest Health Connect packet.

## Troubleshooting

- Если Mi Fitness не показывает часы как connected, сначала чинить Mi Fitness pairing.
- Если Mi Fitness показывает свежий pulse, но Watch Guard пустой, проверить Health Connect permissions и Health Connect DB rows для `com.xiaomi.wearable`.
- Если Health Connect содержит только старые Mi Fitness rows, открыть Mi Fitness foreground и force watch sync.
- Если Watch Guard повторно читает одно и то же значение, проверить HR row timestamp; dedupe идёт по source measurement time.
