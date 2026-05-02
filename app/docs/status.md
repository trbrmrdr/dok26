# App status

Дата последней консолидации: 2026-05-02.

## Уже закреплено

- Основной UI переведён на 4 таба: `Профиль`, `Данные`, `Часы`, `GPS`.
- Старые основные экраны убраны из product flow.
- Созданы слои `PermissionsLayer`, `NotificationsLayer`, `StorageLayer`, `WatchLayer`, `GpsLayer`, `BootLayer`, `ProfileLayer`.
- `TimeHelper` используется для stale-check, timestamp formatting и next-run logic.
- `RuntimeDataCore` вынесен как общий collector path между foreground и headless runtime.
- Android Health Connect bridge подключён для heart rate, SpO2, steps и calories runtime-read.
- Android Health Connect bridge локально прочитал и выгрузил pulse из Mi Fitness (`com.xiaomi.wearable`) на Redmi Note 8T.
- Watch route поддерживает отдельные source adapters: Health Connect, generic BLE, Haylou/FitCloud SDK, Zepp SDK placeholder/internal adapter.
- Upload отправляет location, health, snapshots и runtime logs на `/api/mobile/*`.
- Runtime logs переведены в SQLite outbox `runtime_log_samples`; upload оставляет успешные строки локально как `uploaded`.
- Runtime log events отправляются с датами, `tags` и `context`; чувствительные ключи/headers редактируются до записи и upload.
- Release APK с Haylou/FitCloud bridge собирался и устанавливался на Redmi Note 8T.

## Живые зоны риска

- `AppController` ещё остаётся transitional orchestration и требует дальнейшего утончения.
- `WatchLayer` нужно дальше дробить на discovery, pairing, sync, SDK adapters, persistence и auto-check flow.
- Health freshness/dedupe должен опираться на фактический `measuredAtIso`.
- Реальный Haylou/FitCloud runtime sync нужно проверить на Redmi Note 8T с HAYLOU RT / LS05s.

## Куда писать новые выводы

- Новые стабильные app-правила -> `app/docs/architecture.md`.
- Runtime/upload/storage решения -> `app/docs/runtime-upload.md`.
- Рабочий ход задачи -> `docs/logs/<task>.md` или `docs/logs/<task>/`.
