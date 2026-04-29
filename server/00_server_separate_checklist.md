# Server Separate Checklist

Этот файл не смешивается с текущим frontend-first этапом.

Принцип:

- сервер делаем отдельным контекстом;
- не блокируем мобильную разработку ожиданием backend;
- сервер принимает уже подготовленные мобильной частью payload'ы.
- текущий этап сервера: `skeleton + admin + db access layer + MVP ingest`;
- предметные endpoints добавлены только под мобильный debug/ingest, без сложной auth-модели;
- финальные миграции и полноценные route modules делаем позже.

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
- [x] Есть новый план: `mobile API routes` отдельно и `admin/admin API` отдельно
- [x] Убраны дублирующие `server/rules`, чтобы не держать несколько источников правды
- [x] Создана краткая дорожная карта в `server/01_server_short_checklist.md`
- [x] Создан файл передачи в следующий контекст `server/04_server_next_context_tasks.md`

## 2. Что осталось

- [x] Поднять реальный `server-express`
- [x] Поднять `pg` connection layer
- [x] Поднять `health + diagnostics`
- [x] Поднять `generic admin CRUD router`
- [x] Поднять отдельную `react-admin` админку
- [x] Подключить allowlist только для `dok26.*`
- [ ] Вынести DB access patterns и logs в отдельные server services
- [x] Добавить минимальный MVP ingest API для телефона, GPS/health/log chunks
- [ ] Разнести mobile API по отдельным routes
- [ ] Разнести admin API по отдельным routes
- [ ] Доработать admin UI: фильтры, сортировки, пагинация, графики, карта

## 3. Что не делаем сейчас специально

- [x] Не режем сервер сразу на `users/devices/sync/alerts/...`
- [x] Не пишем пока полный production ingestion flow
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

- [x] `stable_device_key`
- [x] `external_user_key`
- [x] `device_id`
- [x] `source_adapter_id`
- [x] `recorded_start_at / recorded_end_at`
- [x] `GPS chunk + accuracy + GeoJSON`
- [x] `health chunk`
- [x] `runtime log chunk`
- [ ] `alert payload`

## 6. Переход к полноценному API

- [x] SQL стабилизирован под chunk-based MVP
- [x] понятны минимальные payload'ы мобильной части
- [ ] готов `generic admin CRUD`
- [ ] готов `health + diagnostics`
- [ ] следующий шаг: выполнить `server/04_server_next_context_tasks.md`
