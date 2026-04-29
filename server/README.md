# Watch Guard Server

Текущая серверная фаза:

- [x] `Express skeleton`
- [x] `DB access layer`
- [x] `generic admin CRUD`
- [x] `react-admin` админка
- [x] chunk-based SQL MVP
- [ ] разнести mobile/admin API по отдельным routes

Почему так:

- сейчас нужно быстро получить рабочий backend-контур;
- нужен инструмент для проектирования и ручной работы с базой;
- mobile API и admin API дальше нужно разделить, чтобы один файл routes не разрастался.

Текущее правило этапа:

- текущий ingest пока работает как MVP;
- следующий этап описан в `04_server_next_context_tasks.md`;
- база применяется пользователем отдельно.

Ключевые документы:

- [00_server_separate_checklist.md](./00_server_separate_checklist.md)
- [01_server_short_checklist.md](./01_server_short_checklist.md)
- [03_server_db_mvp.md](./03_server_db_mvp.md)
- [04_server_next_context_tasks.md](./04_server_next_context_tasks.md)
- [schema.watch_guard_mvp.sql](./schema.watch_guard_mvp.sql)
- [server_mvp_rules.md](./server_mvp_rules.md)

## Что уже поднимается

- `server/runtime`
- `server/admin_panel`

## Быстрый запуск

### Runtime

```bash
cd server/runtime
npm install
cp .env.example .env
npm run dev
```

### Admin panel

```bash
cd server/admin_panel
npm install
cp .env.example .env
npm run dev
```

По умолчанию:

- server: `http://localhost:4100`
- health: `http://localhost:4100/api/health`
- admin api: `http://localhost:4100/admin`
- admin ui: `http://localhost:5174`

## Новые MVP endpoints

- `POST /api/devices/register` — регистрирует пользователя и телефон/часы по `stableDeviceKey`.
- `POST /api/ingest/location-chunk` — сохраняет GPS chunk до 30 точек.
- `POST /api/ingest/health-chunk` — сохраняет health chunk до 30 samples.
- `POST /api/ingest/runtime-log-chunk` — сохраняет runtime/log chunk до 30 events.
- `POST /api/ingest/device-snapshot` — сохраняет permission/runtime snapshot.
- `GET /api/map/devices` — последние координаты/геометрия устройств для карты.
- `GET /api/diagnostics/devices` — последние состояния устройств для удалённой диагностики.

Подробный payload описан в [03_server_db_mvp.md](./03_server_db_mvp.md).
