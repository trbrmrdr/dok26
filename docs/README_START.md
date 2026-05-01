# dok26 project docs

Этот файл - главный вход в проектную документацию. Его нужно читать первым в новом контексте, чтобы понять, куда писать выводы и где искать актуальные правила.

## Карта документации

- `docs/logs/` - активные задачи, рабочий контекст и передача между отдельными сессиями.
- `docs/sdk/` - изучение и правила интеграции внешних SDK: Haylou/FitCloud, Zepp и будущие vendor SDK.
- `docs/devices/` - device lab: реальные телефоны, часы, adb-скрипты, inventory и ignored captures.
- `app/docs/` - стабильные правила и текущий статус Flutter-приложения.
- `server/docs/` - стабильные правила, API/storage и текущий статус сервера/админки.

Vendored README/CHANGELOG внутри `app/vendor/` и generated README внутри platform-папок не являются проектными правилами.

## Как работать с logs

`docs/logs` хранит задачи, а не общие правила проекта.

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

## Актуальные входные документы

- [App architecture](../app/docs/architecture.md)
- [App runtime and upload](../app/docs/runtime-upload.md)
- [App status](../app/docs/status.md)
- [Server API and storage](../server/docs/api-and-storage.md)
- [Server admin](../server/docs/admin.md)
- [Server rules](../server/docs/rules.md)
- [Haylou FitCloud SDK](sdk/haylou-fitcloud.md)
- [Zepp App SDK](sdk/zepp-app-sdk.md)
- [Devices lab](devices/README.md)

## Активные task logs

- [Device identity, runtime logs, admin diagnostics](logs/2026-04-30-device-identity-runtime-logs-admin-diagnostics.md)
- [Device diagnostics runtime logs split](logs/device-diagnostics-runtime-logs/00_overview.md)
- [Admin linked phone geo scope](logs/2026-04-30-admin-linked-phone-geo-scope.md)
