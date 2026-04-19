# Server Project Structure

## Текущая цель

Сейчас собираем не полный backend продукта, а минимальный серверный контур:

- `Express runtime`
- `pg connection layer`
- `generic admin CRUD`
- `react-admin panel`

## Целевая структура

```text
server/
  README.md
  00_server_separate_checklist.md
  01_server_short_checklist.md
  03_server_db_mvp.md
  schema.watch_guard_mvp.sql
  server_mvp_rules.md
  rules/
    00_server_project_structure.md
    01_server_current_phase_rules.md
  runtime/
    package.json
    tsconfig.json
    .env.example
    sources/
      server.ts
      config.ts
      database/
        connection.ts
        schemaUtils.ts
      middleware/
        logger.ts
        error-handler.ts
        admin-basic-auth.ts
      routes/
        index.ts
        health.ts
        admin.ts
      services/
      types/
      utils/
  admin_panel/
    package.json
    vite.config.ts
    src/
      App.tsx
      dataProvider.tsx
      authProvider.tsx
      resources/
      components/
      utils/
```

## Статус по структуре

### Уже создано

- [x] `server/rules/`
- [x] `server/runtime/sources/`
- [x] `server/admin_panel/src/`
- [x] `server/runtime/package.json`
- [x] `server/runtime/tsconfig.json`
- [x] `server/runtime/sources/server.ts`
- [x] `server/runtime/sources/config.ts`
- [x] `server/runtime/sources/database/connection.ts`
- [x] `server/runtime/sources/routes/index.ts`
- [x] `server/runtime/sources/routes/health.ts`
- [x] `server/runtime/sources/routes/admin.ts`
- [x] `server/admin_panel/package.json`
- [x] `server/admin_panel/src/App.tsx`
- [x] `server/admin_panel/src/dataProvider.ts`

### Ещё пусто

- [ ] предметные route modules
- [ ] repository/service слой под реальную SQL-схему
- [ ] миграции и полная SQL wiring

## Ограничение текущего этапа

Сейчас не делим backend на много route modules.

На этом этапе достаточно:

- `routes/index.ts`
- `routes/health.ts`
- `routes/admin.ts`

Все бизнес-модули уровня:

- `users.ts`
- `devices.ts`
- `sync.ts`
- `alerts.ts`

откладываются до следующего этапа.
