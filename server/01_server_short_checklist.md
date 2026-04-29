# Server Short Checklist

Короткий статус без деталей.

## Сейчас

- [x] ТЗ сервера собрано
- [x] SQL-черновик есть
- [x] Паттерны из `spi.ski/server` изучены
- [x] Паттерны из `admin_panel.marmelab` изучены
- [x] Решено: сначала один общий router и admin

## Следующие шаги

- [x] Создать `package.json` сервера
- [x] Создать `tsconfig` сервера
- [x] Поднять `server.ts`
- [x] Поднять `config.ts`
- [x] Поднять `database/connection.ts`
- [x] Поднять `middleware/logger.ts`
- [x] Поднять `middleware/error-handler.ts`
- [x] Поднять `routes/index.ts`
- [x] Поднять `routes/health.ts`
- [x] Поднять `routes/admin.ts`
- [x] Поднять `admin_panel`

## После этого

- [x] Подключить SQL под chunk-based MVP
- [x] Подключить реальные CRUD к новым `dok26.*`
- [x] Подключить минимальные предметные API endpoints для mobile ingest
- [ ] Разнести mobile API по отдельным route modules
- [ ] Разнести admin API по отдельным route modules
- [ ] Доработать admin UI: фильтры, сортировка, редактирование, графики, GPS-карта
- [ ] Подключить Flutter upload-клиент к mobile API
- [ ] Применить SQL на серверной БД

## Передача в следующий контекст

- [x] Подготовлен план: `server/04_server_next_context_tasks.md`
