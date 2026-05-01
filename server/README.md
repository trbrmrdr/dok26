# Watch Guard Server

Server runtime and admin panel for dok26 / Watch Guard.

## Текущая структура

- `runtime/` - Express API runtime.
- `admin_panel/` - React-admin based admin UI.
- `docs/` - стабильная серверная документация.
- `runbooks/` - эксплуатационные проверки.
- `schema.watch_guard_mvp.sql` - актуальная SQL-схема MVP.

## Документация

- [API and storage](docs/api-and-storage.md)
- [Admin](docs/admin.md)
- [Rules](docs/rules.md)
- [Status](docs/status.md)
- [Mobile upload channel runbook](runbooks/mobile-upload-channel.md)

## Быстрый запуск

Runtime:

```bash
cd server/runtime
npm install
cp .env.example .env
npm run dev
```

Admin panel:

```bash
cd server/admin_panel
npm install
cp .env.example .env
npm run dev
```

По умолчанию:

- server: `http://localhost:4100`
- health: `http://localhost:4100/api/health`
- mobile API: `http://localhost:4100/api/mobile`
- admin API: `http://localhost:4100/admin-api`
- admin UI: `http://localhost:5174`

## Основные API зоны

- `/api/mobile/*` - mobile registration, bootstrap, policy, chunks, snapshots, sync.
- `/api/ingest/*` - compatibility aliases для старых/manual flows.
- `/admin-api/*` - admin resources, device details, charts, map.
- `/admin/*` - generic legacy/fallback admin routes.

Новые серверные правила и итоги задач нужно писать в `server/docs/`, а активный ход задач - в `docs/logs/`.
