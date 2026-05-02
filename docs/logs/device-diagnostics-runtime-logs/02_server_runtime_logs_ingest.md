# Контекст 2: серверный ingest и хранение runtime logs

Дата: 2026-04-30

## Цель

Сервер должен принять полный девайсовый runtime log, сохранить его в текущую chunk-based модель и дать админке удобное чтение событий.

## Текущая серверная модель

Таблица `runtime_log_chunks` уже есть и подходит для MVP:

- `device_id`
- `owner_user_id`
- `chunk_key`
- `recorded_start_at`
- `recorded_end_at`
- `event_count`
- `max_level`
- `scopes`
- `events JSONB`
- `summary JSONB`

Переделывать таблицу сейчас не нужно.

## Что изменить

### Нормализация events

Сейчас сервер сохраняет базовые поля:

- `t`
- `level`
- `scope`
- `message`
- `context`

Нужно расширить нормализацию так, чтобы не терялись:

- `tags`
- `operation`
- `stage`
- `result`
- `durationMs`
- `adapterId`
- `sourcePackageName`
- `measuredAtIso`
- `receivedAtIso`
- `localRecordId`
- `chunkKey`
- `snapshotKey`
- `error`
- `stackTrace`

Если часть этих полей пришла внутри `context`, сохранять внутри `context`. Если пришла на верхнем уровне event, можно переложить в `context` или оставить в event, но контракт должен быть единым.

### Summary

Расширить `summary` chunk-а:

- `firstMessage`
- `lastMessage`
- `errorCount`
- `warnCount`
- `scopes`
- `tags`
- `operations`
- `firstEventAt`
- `lastEventAt`

### Scopes

`scopes` должен собираться из всех events в chunk:

- `gps`
- `health_layer`
- `health_connect`
- `watch`
- `ble`
- `permissions`
- `upload`
- `network`
- `background`
- `storage`
- `server_policy`
- `app_update`
- `runtime`

Сервер не должен отклонять новый scope только потому, что он неизвестен. Если scope пустой, ставить `runtime`.

## Идемпотентность

Сохраняем текущее правило:

- уникальность `(device_id, chunk_key)`;
- повторная отправка того же chunk обновляет запись, но не создаёт дубль;
- после успешного сохранения обновляется `sync_cursors.runtime_logs`.

## Device key

Сохраняем текущее правило:

- если у device уже есть enabled key, log chunks без ключа отклоняются;
- сервер хранит только hash/prefix;
- ключ не показывать в админке полностью.

## Read API для админки

Нужен endpoint:

`GET /admin-api/devices/:deviceId/runtime-events`

Параметры:

- `scope=single|linked|owner`
- `from`
- `to`
- `level`
- `scopeFilter` или `eventScope`
- `tag`
- `text`
- `operation`
- `stage`
- `result`
- `appVersion`
- `packageName`
- `sourceDeviceId`
- `page`
- `perPage`

Ответ должен отдавать events построчно, а не chunks:

```json
{
  "data": [
    {
      "id": "chunkId:eventIndex",
      "chunk_id": "000123",
      "device_id": "000001",
      "source_app_version": "1.0.1+2",
      "source_package_name": "com.example.watch_guard_flutter",
      "t": "2026-04-30T10:00:00.000Z",
      "level": "warn",
      "scope": "health_connect",
      "message": "Health Connect returned empty result",
      "tags": ["health_connect", "empty"],
      "context": {}
    }
  ],
  "total": 1
}
```

Для React-admin можно также поддержать headers `X-Total-Count` и `Content-Range`.

## Diagnostic window API

Позже нужен агрегирующий endpoint:

`GET /admin-api/devices/:deviceId/diagnostic-window`

Он должен вернуть за один time range:

- `locationPoints`
- `locationChunks`
- `healthSamples`
- `runtimeEvents`
- `snapshots`
- `devices`

Это нужно для админской утилиты, чтобы GPS/health/logs/snapshots не расходились по времени из-за разных запросов.

## Acceptance criteria

- Сервер принимает расширенные runtime events.
- `tags/context/operation/stage/result` не теряются.
- Повторный chunk не создаёт дубль.
- `sync_cursors.runtime_logs` обновляется.
- Можно получить развёрнутую ленту runtime events через admin API.
- Фильтры по времени, level, scope/tag и appVersion работают.

## Рабочий лог

### 2026-05-01

- Проверены `server/docs/rules.md`, `server/docs/api-and-storage.md`, текущий `runtime-log-chunks.service.ts` и `admin-api/devices.ts`.
- Серверный ingest расширен на canonical fields runtime event: `tags`, `operation`, `stage`, `result`, `durationMs`, `adapterId`, `sourcePackageName`, `measuredAtIso`, `receivedAtIso`, `localRecordId`, `chunkKey`, `snapshotKey`, `error`, `stackTrace`; исходный `context` сохраняется.
- `summary` runtime chunk теперь содержит `scopes`, `tags`, `operations`, `firstEventAt`, `lastEventAt` вместе с first/last message и warn/error counts.
- Добавлен admin read API `GET /admin-api/devices/:deviceId/runtime-events` с построчными events, `X-Total-Count`, `Content-Range` и фильтрами по time range, level, event scope, tag, text, operation/stage/result, app/package/source device.
- В текущем рабочем дереве параллельный контекст уже добавил черновой `diagnostic-window`; эту часть не расширял как отдельную задачу, только сохранил совместимость с runtime-events.
- Проверка компиляции: `npm run server:type-check` и `npm run server:build` прошли без ошибок.
