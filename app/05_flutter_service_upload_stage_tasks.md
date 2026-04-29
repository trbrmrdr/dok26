# Этап: постоянный сбор и отправка данных

Дата контекста: 2026-04-30.

## Цель

Сделать приложение сервисом, который всегда собирает доступные данные, пишет их в локальную базу и отправляет pending-очередь на сервер без ожидания полной пачки.

## Решения этапа

- UI не является владельцем сбора, он только показывает состояние и меняет настройки.
- Каждый модуль включается отдельно после своего permission: GPS, Health Connect, BLE/часы, upload.
- Pending-данные отправляются на ближайшем upload tick.
- Chunk size нужен только как верхняя граница нагрузки на сервер.
- Дефолт upload interval: 30 секунд.
- Дефолт max chunk size: 30 записей.
- `historySyncMinutes`, `uploadTargetChunkSize`, `uploadMaxBatchAgeMinutes` убираются из рабочей policy.
- Настройки таймингов переводятся в seconds-поля, чтобы серверный конфиг мог выставлять значения чаще минуты.
- Register/bootstrap не должен выполняться перед каждым upload. Upload использует сохранённый `serverDeviceId`, а регистрацию делает только если id ещё нет.

## Первый этап реализации

- Обновить rules на русском, чтобы контекст не потерялся.
- Упростить `AppSettings`: seconds-поля и только нужные upload-настройки.
- Обновить Profile/GPS UI под seconds-поля.
- Перевести foreground/background таймеры GPS, watch freshness и upload на seconds-поля.
- Переделать upload drain: pending есть -> отправляем до `uploadMaxChunkSize`.
- Отфильтровать пустые health samples, чтобы они не ломали отправку.
- После permission action перезапускать loops и делать быстрый сбор/отправку, где это возможно.
- Проверить `flutter analyze` и debug APK.

## Следующий этап

- Подключить серверный policy/config endpoint.
- Добавить attempts/last_error/last_attempt/uploaded_at для outbox.
- Добавить runtime logs upload, если серверный API уже готов.
- Развести identity bootstrap и data upload в отдельные lifecycle-события сервиса.
