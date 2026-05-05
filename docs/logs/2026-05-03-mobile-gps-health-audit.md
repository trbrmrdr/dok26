# Mobile GPS/health audit

## Цель

- Проверить, как мобильное приложение собирает GPS-координаты, сохраняет их локально и отправляет на сервер.
- Понять, возможна ли ситуация, когда health/watch данные пришли за дату измерения, а GPS chunk за тот же период не пришёл.
- Найти места, где GPS точки могут дублироваться или, наоборот, пропускаться.

## Вопросы

- Какие условия включают/останавливают GPS collection?
- Когда координата не пишется в локальную базу?
- Когда локальная GPS запись не попадает в upload chunk?
- Есть ли гарантия, что health/watch upload всегда сопровождается GPS upload?
- Как новые server-side GPS compression rules влияют на мобильный flow?

## Что нельзя ломать

- Текущую chunk-based модель upload.
- Runtime logs как диагностический источник причин пропуска.
- Server policy для GPS interval, accuracy target, retry и min distance.
- Существующие mobile settings и foreground/background runtime.

## План

- Разобрать `gps_layer.dart`, `background_runtime.dart`, `gps_policy_service` и location capture service.
- Разобрать local database insert/load pending/mark uploaded для GPS.
- Разобрать `upload_service.dart`: порядок location/health/runtime chunks и retry behavior.
- Сравнить GPS flow с health/watch flow.
- Зафиксировать выводы и рекомендации.

## Статус

- 2026-05-03: аудит начат.
- 2026-05-05: аудит GPS/HealthConnect attribution продолжен, внесены точечные правки без изменения серверной схемы.

## Выводы по GPS

- GPS собирается только через системную геолокацию телефона (`geolocator` / browser geolocation). В текущем коде нет чтения GPS route/координат из Health Connect или часов.
- Health/watch collectors и GPS runtime независимы. Поэтому ситуация "health chunk пришёл, а нового GPS chunk за ту же дату нет" возможна и не означает автоматическую потерю GPS:
  - GPS мог быть fresh по `gpsIntervalSeconds`;
  - GPS мог быть заблокирован выключенной location service или permissions;
  - foreground fallback не снимает точку, если headless runtime владеет сбором и последняя точка ещё свежая;
  - upload отправляет pending queues по типам независимо: pending health может уйти даже без нового pending location.
- Локальная защита от повторов работает по `ward_id + device_id + source_adapter_id + measured_at_iso`: новая запись должна быть строго новее последней для этого источника. Это отсекает старые повторы, но не запрещает одинаковые координаты с новым временем.
- Сервер дополнительно сжимает consecutive duplicate GPS points внутри одного location chunk радиуса 1 м, сохраняя первую и последнюю точку серии. Это уменьшает карту, но не является полной меж-chunk дедупликацией.

## Принятые решения

- Не возвращаться к гипотезе "часы отдают GPS через Health Connect", пока в коде нет явного route/location collector. Текущий продуктовый GPS-источник - телефонный GPS.
- Развести GPS-источник и активные часы:
  - `sourceAdapterId` у новых GPS records теперь `phone_gps`;
  - старые pending GPS rows с adapter id часов при upload нормализуются в `phone_gps`;
  - связь с активным локальным устройством остаётся отдельно в `deviceId` локальной записи и уходит в JSON точки как `localDeviceId` / `linkedDeviceId`, плюс в chunk `meta`.
- Health upload больше не должен смешивать разные collectors в один непонятный `mixed_health` chunk:
  - health chunk режется по `sourceAdapterId` так же, как по source app identity;
  - каждый health sample несёт `sourceAdapterId`;
  - сервер сохраняет sample-level `sourceAdapterId` в JSON samples и summary/meta.

## Что изменено

- Mobile:
  - `gps_layer.dart`, `background_runtime.dart`: GPS records пишутся с `sourceAdapterId=phone_gps`, а не adapter id активных часов.
  - `upload_service.dart`: location/health chunks группируются по source app + source adapter; location points несут `sourceAdapterId`, `localDeviceId`, `linkedDeviceId`; health samples несут `sourceAdapterId`.
- Server:
  - `location-chunks.service.ts`: принимает и сохраняет point-level GPS attribution; default location source теперь `phone_gps`.
  - `health-chunks.service.ts`: принимает и сохраняет sample-level health `sourceAdapterId`, пишет source adapter summary/meta.
  - Admin API (`devices.ts`, `charts.ts`, `map.ts`): отдаёт adapter/source attribution для health samples, GPS chunks и GPS points.
- Admin panel:
  - Diagnostic window показывает adapter для health samples, GPS chunks и GPS coordinates.
  - Map popups показывают GPS adapter, linked device и health adapter.

## Проверки

- `server/runtime`: `npm run build`, `npm run type-check` прошли.
- `server/admin_panel`: `npm run build`, `npm run type-check` прошли.
- `app`: `flutter analyze lib/core/layers/gps_layer.dart lib/core/state/background_runtime.dart lib/core/services/upload_service.dart` прошёл через `/Users/trbrmrdr/Library/Flutter/bin/flutter`.
- `app`: `flutter test test/local_database_backend_test.dart test/runtime_data_core_test.dart` прошёл.
