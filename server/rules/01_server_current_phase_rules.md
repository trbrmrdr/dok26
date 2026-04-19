# Current Server Phase Rules

## 1. Главный принцип этапа

Сейчас делаем:

- общий server skeleton;
- общий router;
- admin CRUD;
- admin panel;
- базовый DB layer;
- health и diagnostics.

Сейчас не делаем:

- полный предметный REST API;
- много route modules;
- сложную auth-систему;
- сложную бизнес-логику;
- финальную SQL wiring всех таблиц.

## 2. Что брать из `spi.ski`

Берём паттерны:

- `database/connection.ts`
- `schemaUtils.ts`
- `safeDbQuery`
- `safeDbTransaction`
- `health check`
- `request logger`
- `generic admin CRUD`
- `react-admin dataProvider`
- `Basic Auth` для admin

Не переносим:

- telegram
- payments
- media uploads
- лишние middleware
- доменную логику `spi.ski`

## 3. Router policy

На текущем этапе:

- один `api/index.ts`
- один `health.ts`
- один `admin.ts`

Добавление отдельных `users/devices/sync/...` роутеров делаем только когда Flutter начнёт реально бить в API.

## 4. DB policy

Пока SQL не финализирован:

- connection layer делаем сразу;
- repository layer делаем минимальным;
- CRUD для admin делаем через allowlist;
- schema name целим в `dok26`.

## 5. Admin policy

Админка сейчас нужна не для красивого продукта, а для:

- ручной работы с таблицами;
- проверки схемы;
- просмотра и редактирования записей;
- проектирования SQL и фильтров.

Значит:

- `react-admin`
- `Basic Auth`
- generic resources
- `dok26.table_name`

## 6. Definition of done для текущего этапа

Этап считается собранным, когда есть:

- [x] поднимаемый Express сервер;
- [x] живой `/api/health`;
- [x] живой `/admin/:schema/:table`;
- [x] подключение к Postgres;
- [x] отдельная админка, которая читает `dok26.*`;
- [x] deployable `.env.example` и scripts.

## 7. Что остаётся за пределами этого этапа

- реальные business endpoints для mobile app;
- repository/service слой под подтверждённую SQL-схему;
- идемпотентный ingestion flow;
- auth кроме `Basic Auth` для admin;
- deploy-конфиг хостинга;
- миграции и seed.
