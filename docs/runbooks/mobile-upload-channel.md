# Mobile Upload Channel Runbook

Цель: быстро понять, почему локальные записи/GPS есть, а сервер их не принимает.

## Короткая модель

Приложение отправляет данные так:

1. Берёт server URL из `AppEnvironment`: по умолчанию `https://api.dok26.z4m.online`, для локального стенда только явно через `--dart-define=WATCH_GUARD_SERVER_URL=...`.
2. Старые сохранённые значения `serverBaseUrl`, `serverDeviceKey` и `serverStableDeviceKey` в профиле больше не управляют отправкой.
3. Регистрирует устройство через `/api/mobile/devices/register`.
4. Создаёт локальный per-device key и отправляет его в register body как `deviceKey`.
5. Все следующие chunks отправляет с тем же `deviceKey`.
6. Сервер помечает chunks принятыми, а приложение помечает локальные rows `uploaded`.

## Главные причины, почему не отправляется

1. В сборку явно передали локальный `WATCH_GUARD_SERVER_URL`, например `http://10.0.2.2:4100`.
   Это работает только в эмуляторе. Для телефона нужен дефолтный production API или явный `WATCH_GUARD_SERVER_URL=https://api.dok26.z4m.online`.

2. На сервере остался старый deployment-wide ingest gate.
   Симптом: auth probe возвращает `401 Invalid ingest key`.

3. Устройство уже зарегистрировано с per-device key, а приложение потеряло локальный ключ.
   Симптом: `401 Device key is required` или `401 Invalid device key`.
   Обычно лечится кнопкой `Проверить сервер`, повторной регистрацией или очисткой/пересозданием server registration state.

4. Сервер или база недоступны.
   Симптом: `health/ready` не `200` или `Database is unavailable`.

5. Pending-очередь пустая или содержит только пустые health rows.
   Симптом: `No pending rows to upload` или `Only empty health rows were pending`.

## Диагностический скрипт

Безопасная проверка канала без записи данных:

```bash
bash scripts/check_dok26_mobile_upload_channel.sh
```

Что означает результат:

- `health readiness HTTP 200` - API и база живы.
- `auth probe HTTP 400` - auth не заблокировал канал; запрос дошёл до register validation.
- `auth probe HTTP 401` - на сервере всё ещё развёрнут старый ingest gate или включена несовместимая защита регистрации.
- `auth probe HTTP 503` - на сервере развёрнута старая сборка с обязательным ingest key без заданного key в env.

Полная проверка с записью диагностического устройства и chunks:

```bash
bash scripts/check_dok26_mobile_upload_channel.sh --full-write
```

С конкретным сервером:

```bash
bash scripts/check_dok26_mobile_upload_channel.sh \
  --api-base https://api.dok26.z4m.online/api \
  --full-write
```

## Стоит ли включать общий ingest token

В текущем MVP общий ingest token удалён из серверной модели. Его не нужно включать, потому что он легко ломает старые APK и мешает понять, работает ли сам upload/outbox.

Что используем сейчас:

- admin auth для админки;
- rate limit для публичного API;
- validation и idempotency на server ingest;
- автоматический per-device key после регистрации устройства.

Если позже нужна защита регистрации от мусора, лучше добавить отдельный enrollment/invite token с понятным UI и миграцией, а не скрытый env-флаг.

## Что смотреть в приложении

Открой `Профиль -> Серверная отправка`:

- URL и ручные ключи больше не показываются и не редактируются в профиле.
- `Server status` должен быть `ok`; если сервер недоступен, смотри `Reachability`.
- `Last upload -> Error` покажет точный HTTP status.
- `Device registration` должен иметь `Device id`.

Открой `Данные -> Server sync summary`:

- `Pending local rows` показывает, есть ли что отправлять.
- `Accepted chunks` показывает, какие GPS/Health/State chunks сервер уже принял.
