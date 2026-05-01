# Контекст 1: телефонный runtime log outbox

Дата: 2026-04-30

## Цель

Сделать полный девайсовый лог на телефоне:

- все важные события приложения сохраняются локально;
- текущая система отображения логов в приложении продолжает работать;
- логи отправляются на сервер чанками до 30 events;
- телефон не перегревается и не тратит лишнюю батарею;
- после успешной отправки логи пока остаются на телефоне, чтобы накопить историю для отладки.

## Текущее состояние

Сейчас runtime logs:

- пишутся через `runtimeLog(...)`;
- отображаются через `AppDebugConsole` / Logarte;
- частично сохраняются в `SharedPreferences`;
- отправляются через `/mobile/runtime/log-chunks`;
- после успешного upload удаляются из pending-store.

Слабые места:

- сохраняются не все события;
- нет нормальной SQLite outbox-модели;
- нет полноценного `tags/context` формата;
- текущий pending-store не рассчитан на большой объём;
- после upload лог исчезает локально, а сейчас нужно накопление.

## Целевая локальная модель

Добавить SQLite-таблицу:

`runtime_log_samples`

Поля:

- `id TEXT PRIMARY KEY`
- `recorded_at_iso TEXT NOT NULL`
- `created_at_iso TEXT NOT NULL`
- `scope TEXT NOT NULL`
- `level TEXT NOT NULL`
- `message TEXT NOT NULL`
- `tags_json TEXT NOT NULL DEFAULT '[]'`
- `context_json TEXT NOT NULL DEFAULT '{}'`
- `upload_state TEXT NOT NULL DEFAULT 'queued'`
- `uploaded_at_iso TEXT`
- `upload_attempt_count INTEGER NOT NULL DEFAULT 0`

Индексы:

- `recorded_at_iso DESC`
- `upload_state, recorded_at_iso ASC`
- `scope, recorded_at_iso DESC`
- `level, recorded_at_iso DESC`

## Формат события

Минимальный формат для отправки:

```json
{
  "t": "2026-04-30T10:00:00.000Z",
  "level": "debug|info|warn|error|fatal",
  "scope": "gps|health_layer|permissions|upload|network|...",
  "message": "human readable event",
  "tags": ["health_connect", "collector", "empty"],
  "context": {
    "operation": "collect_health",
    "stage": "start|success|failed|skipped",
    "result": "ok|empty|partial|error",
    "durationMs": 120,
    "adapterId": "health_connect",
    "sourcePackageName": "com.google.android.apps.healthdata",
    "measuredAtIso": "2026-04-30T10:00:00.000Z",
    "receivedAtIso": "2026-04-30T10:00:03.000Z",
    "localRecordId": "local row id",
    "chunkKey": "runtime:...",
    "error": "short error",
    "stackTrace": "optional stack"
  }
}
```

## Источники логов

Писать в outbox нужно из:

- `runtimeLog(...)`;
- `AppDebugConsole.log(...)`;
- `AppDebugConsole.network(...)`;
- GPS layer;
- permissions layer;
- watch/health layer;
- Health Connect bridge results;
- upload service;
- background runtime;
- storage/outbox operations;
- app update flow.

Важно: текущий UI логов в приложении не должен пропасть. Новый outbox должен быть дополнительным устойчивым хранилищем, а не заменой визуальной консоли. Если возможно, текущий экран логов можно улучшить за счёт чтения последних записей из SQLite.

## Health layer и пустые приходы

Нужно различать:

- `measuredAtIso` - когда значение было измерено источником;
- `receivedAtIso` - когда наше приложение получило/прочитало результат.

Проблема: health layer может возвращать пустые данные или старое измерение с новым фактом чтения.

На этапе диагностики фиксируем все такие приходы в runtime logs:

- пришёл пустой health result;
- пришёл старый `measuredAtIso`, но новый `receivedAtIso`;
- источник не дал pulse/SpO2/steps/battery;
- Health Connect недоступен, rate-limited или permission partial;
- collector пропущен из-за настройки/permission/runtime status.

Для `health_chunks` текущее правило можно не ломать: пустой health chunk сервер сейчас не принимает. Но сам факт пустого прихода должен быть виден через runtime logs и/или device snapshot. После накопления реальных данных решим, нужна ли отдельная raw health arrivals модель.

## Upload правила

Runtime logs отправлять через текущий endpoint:

`POST /api/mobile/runtime/log-chunks`

Правила:

- максимум 30 events в chunk;
- oldest-first;
- `chunkKey = runtime:<firstId>:<lastId>:<count>`;
- при успешной отправке пока не удалять строки;
- вместо удаления ставить `upload_state = uploaded`, `uploaded_at_iso = now`;
- при ошибке оставлять `queued` или `failed_retryable`;
- retry не должен блокировать GPS/health/device state upload;
- heavy logging не должен запускать бесконечный upload-loop.

Cleanup/retention позже:

- удалить uploaded-логи старше N дней;
- или держать последние N тысяч строк;
- или отдельная кнопка/политика с сервера.

Сейчас cleanup не делаем.

## Нагрузка на телефон

Чтобы телефон не грелся:

- запись логов должна быть короткой и асинхронной;
- network logs не должны сохранять огромные body целиком;
- большие поля обрезать;
- повторяющиеся heartbeat/skipped события throttling-ом схлопывать или считать count;
- upload делать существующим cadence, не запускать отдельный частый таймер;
- batch size оставить 30;
- не делать тяжёлый JSON parsing/rendering на каждом UI кадре.

## Acceptance criteria

- Все важные runtime события попадают в SQLite.
- Экран логов в приложении продолжает показывать события.
- Runtime logs upload отправляет расширенный формат с датами, tags и context.
- После upload строки остаются локально как `uploaded`.
- Повторный upload не создаёт дублей на сервере из-за стабильного `chunkKey`.
- Health-layer пустые приходы видны в runtime logs.
- GPS/health/device state upload не ломается из-за runtime log ошибок.

