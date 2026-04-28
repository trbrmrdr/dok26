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
- [ ] Подключить Flutter upload-клиент к `/api/ingest/*`
- [ ] Применить SQL на серверной БД
