# Watch Guard Server

Текущая серверная фаза:

- [x] `Express skeleton`
- [x] `DB access layer`
- [x] `generic admin CRUD`
- [x] `react-admin` админка
- [ ] предметные API routes и финальная SQL-интеграция

Почему так:

- сейчас нужно быстро получить рабочий backend-контур;
- нужен инструмент для проектирования и ручной работы с базой;
- мобильное API ещё будет уточняться по мере стабилизации payload'ов.

Текущее правило этапа:

- один общий router;
- одна точка входа в API;
- один admin router;
- минимум сущностей и минимум файлов;
- структура и прогресс фиксируются в `server/rules/` и checklists.

Ключевые документы:

- [00_server_separate_checklist.md](./00_server_separate_checklist.md)
- [01_server_short_checklist.md](./01_server_short_checklist.md)
- [03_server_db_mvp.md](./03_server_db_mvp.md)
- [schema.watch_guard_mvp.sql](./schema.watch_guard_mvp.sql)
- [server_mvp_rules.md](./server_mvp_rules.md)
- [rules/00_server_project_structure.md](./rules/00_server_project_structure.md)
- [rules/01_server_current_phase_rules.md](./rules/01_server_current_phase_rules.md)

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
