# Server status

Дата последней консолидации: 2026-04-30.

## Уже есть

- Express runtime в `server/runtime`.
- Postgres connection layer.
- Health endpoints.
- Mobile routes в `routes/mobile/*`.
- Admin API routes в `routes/admin-api/*`.
- Service layer для devices, chunks, snapshots и sync cursors.
- Chunk-based SQL MVP.
- React-admin based admin panel.
- Device detail screen с charts/map/runtime chunks/snapshots.
- Linked device scopes: `single`, `linked`, `owner`.
- Compatibility ingest aliases для старых/manual flows.

## Живые задачи

- Runtime logs нужно перевести в расширенный формат событий и дать expanded read API для админки.
- Admin diagnostics window должен читать GPS, health, snapshots и runtime events как единую timeline.
- Server audit events для rejected ingest/auth/rate-limit пока отложены.
- Production env должен иметь сильные `ADMIN_*` и `DB_*` настройки.

## Куда писать новые выводы

- Server/API/storage rules -> `server/docs/api-and-storage.md`.
- Admin/diagnostics rules -> `server/docs/admin.md`.
- Активный ход задачи -> `docs/logs/<task>.md` или `docs/logs/<task>/`.
