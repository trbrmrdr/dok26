# dok26 project docs

Этот файл - главный вход в проектную документацию. Его нужно читать первым в новом контексте, чтобы понять, куда писать выводы и где искать актуальные правила.

## Что это за приложение

Watch Guard / dok26 - приложение опеки за пожилыми людьми, больными людьми или детьми. Цель MVP - видеть, что с человеком всё в порядке: телефон собирает GPS-координаты, часы или системный health-слой дают реальные измерения здоровья, а сервер и админка показывают свежесть данных, источник и состояние устройства.

Главный сценарий качества: человек находится под наблюдением, часы реально меряют пульс, телефон рядом собирает эти измерения и GPS, приложение передаёт данные на сервер с минимальной задержкой, а админка показывает свежий HR/GPS/source/timing так, чтобы можно было доверять цепочке как рабочему мониторингу состояния человека, а не демо-графику.

Текущий главный health-сценарий - сердцебиение. Для Health layer пульс/HR является главным целевым сигналом: steps-only данные полезны как метрики и диагностика, но не закрывают задачу получения health-данных от часов. Ближайшая техническая цель - добиться, чтобы Xiaomi/Mi Fitness, Haylou/FitCloud и Zepp/Amazfit routes передавали реальные измерения на сервер вместе с GPS, без synthetic/demo rows, без смешивания источников и без повторного сохранения старого измерения как нового. Уведомления по тревогам будут строиться позже поверх этой проверенной data pipeline.

Для серверных исследований устройств главным идентификатором является короткий `devices.id` из админки. Экспорт логов и анализ версий приложения нужно начинать с него: один физический телефон может иметь несколько записей и несколько app versions, поэтому scripts в `docs/devices/scripts/` умеют фильтровать данные по effective source app version так же, как админка.

## Карта документации

- `docs/logs/` - активные задачи, рабочий контекст и передача между отдельными сессиями.
- `docs/sdk/` - изучение и правила интеграции внешних SDK: Haylou/FitCloud, Zepp и будущие vendor SDK.
- `docs/devices/` - device lab: реальные телефоны, часы, adb-скрипты, inventory и ignored captures.
- `app/docs/` - стабильные правила и текущий статус Flutter-приложения.
- `server/docs/` - стабильные правила, API/storage и текущий статус сервера/админки.

Vendored README/CHANGELOG внутри `app/vendor/` и generated README внутри platform-папок не являются проектными правилами.

## Как работать с logs

`docs/logs` хранит задачи, а не общие правила проекта.

Для задач по часам и health SDK сначала нужно читать `docs/sdk/README.md`, затем vendor-документ из `docs/sdk/`, активный task log и device inventory. Это сохраняет цепочку: SDK layer -> live log -> устройство -> app/server implementation.

Если пользователь даёт задачу относительно конкретного файла или папки внутри `docs/logs`, этот файл или папка считаются активным контекстом задачи. Сначала нужно прочитать их, затем при необходимости открыть связанные стабильные документы из `app/docs`, `server/docs`, `docs/sdk` или `docs/devices`. Другие task logs не менять без явной причины.

Если задача маленькая, создаётся один файл:

```text
docs/logs/YYYY-MM-DD-short-task-name.md
```

Если задача разрастается или делится на несколько контекстов, создаётся папка:

```text
docs/logs/task-name/
  00_overview.md
  01_mobile.md
  02_server.md
  03_admin.md
```

Файл задачи должен содержать:

- цель;
- текущие факты;
- решения, которые уже приняты;
- что нельзя ломать;
- план следующих шагов;
- acceptance criteria или definition of done;
- текущий статус, если задача идёт долго.

Во время реализации длинной задачи контекст нужно дописывать в её log-файл или в `00_overview.md`, чтобы другая сессия могла продолжить работу без потери решений.

Если задача делится на post-задачи, внутри папки задачи создаются отдельные файлы по зонам ответственности: mobile/app, server, admin, SDK, device research. Нельзя складывать все детали в один общий лог, если из-за этого теряется читаемость.

## Куда переносить итоги задачи

После реализации задачи стабильные выводы переносятся из `docs/logs` в документацию соответствующей системы:

- Flutter app, runtime, UI, local storage, upload client -> `app/docs/`.
- Server API, DB, ingest, admin API, админка -> `server/docs/`.
- SDK-контракты, source adapter ids, vendor flow -> `docs/sdk/`.
- Факты по реальным устройствам, captures и adb scripts -> `docs/devices/`.

Log-файл при этом остаётся историей задачи, но не должен становиться вторым источником правил. Если правило уже закреплено в `app/docs`, `server/docs` или `docs/sdk`, новые задачи должны ссылаться на этот документ, а не копировать правило заново.

## Правило одного источника правды

Не создавать новые общие папки `docs/rules`, `docs/runbooks`, `docs/audits` без явной причины.

Правила по слоям живут рядом с системой:

- app rules -> `app/docs/`;
- server rules -> `server/docs/`;
- SDK rules -> `docs/sdk/`;
- активная задача -> `docs/logs/`.

Если документ одновременно относится к нескольким системам, он сначала живёт как задача в `docs/logs`, а после реализации его стабильные части разносятся по нужным системам.

## Правило изменения базы

Любая правка серверной базы фиксируется в двух местах:

- полный актуальный SQL для базы с нуля дописывается в `server/schema.watch_guard_mvp.sql`;
- отдельный SQL-скрипт для уже существующей базы создаётся рядом в `server/`, чтобы его можно было выполнить вручную перед деплоем или запуском нового кода.

Отдельный скрипт должен быть идемпотентным и содержать только изменения, нужные живой базе. Массовые backfill/update/delete/drop операции добавляются только если это явно принято в задаче.

## Актуальные входные документы

- [Health SDK layers](sdk/README.md)
- [App architecture](../app/docs/architecture.md)
- [App runtime and upload](../app/docs/runtime-upload.md)
- [App status](../app/docs/status.md)
- [Server API and storage](../server/docs/api-and-storage.md)
- [Server admin](../server/docs/admin.md)
- [Server rules](../server/docs/rules.md)
- [Haylou FitCloud SDK](sdk/haylou-fitcloud.md)
- [Zepp App SDK](sdk/zepp-app-sdk.md)
- [Xiaomi / Mi Fitness route](sdk/xiaomi-mi-fitness.md)
- [Devices lab](devices/README.md)

## Активные task logs

- [App auto-update fix](logs/2026-05-02-app-auto-update-fix.md)
- [Haylou / FitCloud health-layer research для Health Layer](logs/2026-05-02-haylou-fitcloud-health-layer.md)
- [Xiaomi / Mi Fitness health-layer research](logs/2026-05-02-xiaomi-health-layer.md)
- [Zepp / Amazfit health-layer research](logs/2026-05-02-zepp-amazfit-health-layer.md)
- [Server DB device research scripts](logs/2026-05-06-server-db-device-research-scripts.md)
- [ADB device capture script](logs/2026-05-05-adb-device-capture-script.md)
- [Ingest transfer times](logs/2026-05-05-ingest-transfer-times.md)
