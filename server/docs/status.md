# Server status

Дата последней консолидации: 2026-05-02.

## Уже есть

- Express runtime в `server/runtime`.
- Postgres connection layer.
- Health endpoints.
- Mobile routes в `routes/mobile/*`.
- Admin API routes в `routes/admin-api/*`.
- Service layer для devices, chunks, snapshots и sync cursors.
- Chunk-based SQL MVP.
- React-admin based admin panel.
- Device detail screen с phone configuration и diagnostic window для GPS/health/runtime events/snapshots.
- Linked device scopes: `single`, `linked`, `owner`.
- Runtime log ingest сохраняет расширенные event-поля и отдаёт expanded runtime events через admin API.
- Diagnostic window API отдаёт GPS chunks/points, health samples, runtime events и snapshots в одном time range.
- Diagnostic window в админке дозагружает runtime events в таблице при скролле, а не требует загрузки всех событий сразу.
- Location ingest сжимает последовательные GPS-дубли внутри chunk перед записью, сохраняя first/last точки серии и metadata compression stats.
- GPS/health/runtime/snapshot source chunks хранят app version/package на chunk/snapshot уровне; admin-фильтры по версии читают эти поля с fallback к текущему `devices`.
- Sidebar разделён на `Управление` и `Логи / данные`, с ручным доступом к storage/read-model таблицам.
- Compatibility ingest aliases для старых/manual flows.

## Живые задачи

- Server audit events для rejected ingest/auth/rate-limit пока отложены.
- Production env должен иметь сильные `ADMIN_*` и `DB_*` настройки.

## Куда писать новые выводы

- Server/API/storage rules -> `server/docs/api-and-storage.md`.
- Admin/diagnostics rules -> `server/docs/admin.md`.
- Активный ход задачи -> `docs/logs/<task>.md` или `docs/logs/<task>/`.
