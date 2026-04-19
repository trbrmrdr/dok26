# Server Separate Checklist

Этот файл не смешивается с текущим frontend-first этапом.

Принцип:

- сервер делаем отдельным контекстом;
- не блокируем мобильную разработку ожиданием backend;
- сервер принимает уже подготовленные мобильной частью payload'ы.
- текущий этап сервера: `skeleton + admin + db access layer`;
- сейчас делаем `один общий router`, а не раскладываем бизнес-API по модулям;
- финальную SQL-интеграцию и предметные route modules делаем позже.

## 0. Граница серверного контекста

- [x] Сервер вынесен отдельно от Flutter app
- [x] Сервер не должен диктовать текущую логику shell/state
- [x] Сначала фронт, потом полноценный backend flow
- [x] SQL схема уже описана отдельно
- [x] Паттерны для server/admin изучены в `spi.ski/server` и `spi.ski/admin_panel.marmelab`

## 1. Что уже есть

- [x] Есть `server/03_server_db_mvp.md`
- [x] Есть `server/schema.watch_guard_mvp.sql`
- [x] Есть `server/server_mvp_rules.md`
- [x] Есть общее понимание минимальных сущностей
- [x] Есть новый план: сначала `Express skeleton + admin`
- [x] Создана папка `server/rules`
- [x] Создана краткая дорожная карта в `server/01_server_short_checklist.md`

## 2. Что осталось

- [x] Поднять реальный `server-express`
- [x] Поднять `pg` connection layer
- [x] Поднять `health + diagnostics`
- [x] Поднять `generic admin CRUD router`
- [x] Поднять отдельную `react-admin` админку
- [x] Подключить allowlist только для `dok26.*`
- [ ] Вынести DB access patterns и logs в отдельные server services
- [ ] После этого только добавлять предметные API routes

## 3. Что не делаем сейчас специально

- [x] Не режем сервер сразу на `users/devices/sync/alerts/...`
- [x] Не пишем пока полный ingestion flow
- [x] Не вшиваем пока сложную auth-модель
- [x] Не добиваем сейчас SQL до последней миграции
- [x] Не строим пока отдельные background workers на сервере

## 4. Что сервер должен дать на текущем этапе

- [x] Один общий `api router`
- [x] Один общий `admin router`
- [x] Один общий `db connection`
- [x] Один общий `error / logger middleware`
- [x] Один общий `admin data contract` под `react-admin`
- [x] Минимальный deploy shape для hosting

## 5. Что сервер будет принимать позже, после skeleton-этапа

- [ ] `phone_id`
- [ ] `user_id`
- [ ] `device_id`
- [ ] `source_layer`
- [ ] `measured_at`
- [ ] `recorded_at_phone`
- [ ] `value / unit`
- [ ] `location + accuracy`
- [ ] `alert payload`

## 6. Переход к полноценному API

- [ ] SQL стабилизирован
- [ ] понятны минимальные payload'ы мобильной части
- [ ] готов `generic admin CRUD`
- [ ] готов `health + diagnostics`
- [ ] после этого режем API на предметные route modules
