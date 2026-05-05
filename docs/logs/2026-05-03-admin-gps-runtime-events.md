# Admin GPS/runtime events

## Цель

- Runtime events в device diagnostic window не должны грузиться целиком, но должны быть доступны все через дозагрузку при скролле таблицы.
- GPS location chunks должны сжимать последовательные дубли координат на сервере перед записью в `location_chunks`.

## Текущие факты

- Diagnostic window сейчас ставит `runtimeLimit=1000`, поэтому UI показывает вроде `Runtime events shown: 1000/1729`.
- Серверный endpoint `/admin-api/devices/:deviceId/runtime-events` уже поддерживает `page`, `perPage`, фильтры и `total`.
- `location_chunks` хранит максимум 30 точек, это сохраняется. Bulk/chunk на тысячи или миллионы точек не нужен.
- Мобильный upload также ограничивает chunk до 30 rows.

## Принятые решения

- Не менять SQL-схему и не добавлять bulk endpoint.
- Runtime events: оставить diagnostic window ограниченным и дозагружать следующие страницы в таблице по скроллу.
- GPS compression: сжимать только последовательные точки, которые остаются в радиусе 1 м от начала серии. Для серии из дублей сохраняются первая и последняя точки; одиночная точка сохраняется как есть.
- В `location_chunks.meta.locationCompression` сохранять raw/stored/dropped counts и параметры алгоритма.

## Что нельзя ломать

- Идемпотентность upload по `(device_id, chunk_key)`.
- Существующие фильтры diagnostic window: scope, appVersion, packageName, status, time range и log filters.
- Существующую chunk-based storage model и лимит 30 GPS points на chunk.

## Acceptance criteria

- В runtime events tab можно доскроллить вниз, и админка дозагружает следующую страницу без полной загрузки всех событий.
- При ingest GPS chunk последовательные дубли не сохраняются полностью: длинная серия одинакового места становится первой и последней точкой.
- `point_count`, `path_geojson`, `bbox`, first/last coordinates строятся по сжатым точкам.
- Валидация сборки server runtime и admin panel проходит.

## Статус

- 2026-05-03: задача начата.
- 2026-05-03: реализовано.
  - `storeLocationChunk` сжимает последовательные GPS-дубли в радиусе 1 м перед записью.
  - `DeviceDiagnosticsTool` дозагружает runtime events страницами по 300 rows при скролле таблицы.
  - Стабильные правила обновлены в `server/docs/api-and-storage.md`, `server/docs/admin.md`, `server/docs/status.md`.
  - Проверки: `npm --prefix server/runtime run type-check`, `npm --prefix server/admin_panel run type-check`, `npm --prefix server/runtime run build`, `npm --prefix server/admin_panel run build`.
