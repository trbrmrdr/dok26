# Health SDK layers

Этот документ - вход в систему SDK/Health logs. Его цель: сохранить контекст по часам, телефонам, companion apps и SDK-слоям так, чтобы следующая задача могла продолжиться без повторного исследования.

## Слои данных

- L1 `health_layer`: системный health store, сейчас Android Health Connect.
- L2 `haylou_fitcloud_sdk`: прямой Haylou/FitCloud SDK route.
- L2 `xiaomi_wearable_sdk`: будущий Xiaomi SDK route; текущий подтверждённый fallback - Mi Fitness -> Health Connect.
- L2 `zepp_app_sdk`: Zepp/Amazfit SDK/app route.
- L3 `internal_app`: root/captures/private companion DB только для research, не production collector.

Bluetooth / generic BLE не является продуктовым health-слоем. Он может быть полезен для discovery, pairing diagnostics или battery/service research, но не должен быть планом добычи HR/SpO2/steps/history: у текущих Xiaomi, Zepp/Amazfit и Haylou/FitCloud часов реальные health данные идут через companion app -> Health Connect или через официальный vendor/app SDK/API.

## Главное правило Health layer

- Пульс/HR - главный целевой сигнал Health layer всего приложения.
- Если слой вернул только steps/battery/source metadata, но не вернул реальный HR sample, это partial metrics/diagnostics, а не успешное получение health-данных от часов.
- Steps-only данные всё равно нужно сохранять и отправлять с правильными `sourceAdapterId`, `sourcePackageName` и timestamp, но они не закрывают HR-задачу.
- Runtime/UI/admin должны явно писать причину отсутствия HR: permission missing, source has no HR rows, SDK unsupported, rate limited, empty window или другой конкретный статус.
- Для каждой vendor-задачи acceptance должен проверять именно реальный HR: Health Connect HR row или официальный vendor/app SDK/API HR row.

## Где хранить контекст

- Активная работа и live-выводы: `docs/logs/YYYY-MM-DD-*-health-layer.md`.
- Стабильные SDK-контракты и правила source ids: `docs/sdk/*.md`.
- Реальные телефоны, часы, MAC, firmware, companion package/version: `docs/devices/inventory/*.md`.
- ADB/root/capture scripts: `docs/devices/scripts/`.
- App runtime/storage/upload правила после реализации: `app/docs/`.
- Server/API/DB правила после реализации: `server/docs/`.

Log-файл остаётся историей задачи. После подтверждения вывод должен быть перенесён в стабильный SDK или device-документ, чтобы log не стал вторым источником правил.

## Что обязательно фиксировать в device/task log

- телефон: модель, Android/API, serial, root/no-root;
- часы: модель, BLE MAC, firmware, companion app, package, version;
- состояние permissions: Bluetooth, location, body sensors, background, Health Connect;
- Health Connect aggregate counts по source package;
- SDK methods, которые реально вызывались;
- runtime result: status, timeout/error, samples, source package/label;
- storage result: `sourceAdapterId`, `syncState`, row counts;
- что было отклонено как чужой source;
- что нельзя ломать в других SDK routes;
- следующий проверяемый шаг.

## Правила source separation

- Не сохранять данные одного vendor route под device id другого route.
- Не называть fallback успешным SDK-sync, если SDK samples не сохранены.
- Health Connect нужно спрашивать для каждого типа часов, если он включён и доступен: Xiaomi/Mi Fitness, Zepp/Amazfit, Haylou/FitCloud и будущие routes.
- Vendor/app SDK/API нужно спрашивать дополнительно, если он есть или исследуется; успешный Health Connect не должен скрывать SDK/API слой, и наоборот.
- `sourceAdapterId` должен отражать фактический источник записи:
  - Haylou SDK -> `haylou_fitcloud_sdk`;
  - Zepp SDK -> `zepp_app_sdk`;
  - Xiaomi SDK -> `xiaomi_wearable_sdk`;
  - Health Connect foreground -> `android_health_layer`;
  - Health Connect background -> `android_health_background`.
- `android_ble_metrics` / `android_ble_background` считаются legacy/debug identifiers и не должны использоваться для новых production health routes.
- Для Haylou Health Connect fallback разрешён только source Haylou/FitCloud (`com.yingsheng.hayloufun`, Haylou/FitCloud/YingSheng labels).
- Для Xiaomi Health Connect route source должен оставаться `Mi Fitness / com.xiaomi.wearable`.
- Для Zepp Health Connect route source должен оставаться Zepp/Amazfit package, не Haylou/Xiaomi.

## Как начинать новую задачу по часам

1. Прочитать `docs/README_START.md`.
2. Прочитать этот файл.
3. Прочитать vendor SDK документ:
   - `docs/sdk/haylou-fitcloud.md`;
   - `docs/sdk/xiaomi-mi-fitness.md`;
   - `docs/sdk/zepp-app-sdk.md`.
4. Прочитать активный task log из `docs/logs/`.
5. Прочитать device inventory для конкретного телефона/часов.
6. Только после этого менять app/server/admin код.

## План поддержки SDK/Health logs

1. Для каждого vendor route держать один стабильный SDK-документ и один активный task log.
2. После каждого live-теста дописывать результат в task log в тот же день.
3. После подтверждения поведения переносить правило в `docs/sdk/*.md` или `docs/devices/inventory/*.md`.
4. Для каждого найденного source-mixing риска добавлять тест в app.
5. Для каждого нового SDK probe фиксировать:
   - входные параметры;
   - реальные вызванные методы;
   - stage/timeline;
   - raw status без приватных токенов;
   - итоговый `sourceAdapterId`.
