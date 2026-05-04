# App status

Дата последней консолидации: 2026-05-03.

## Уже закреплено

- Основной UI переведён на 4 таба: `Профиль`, `Данные`, `Часы`, `GPS`.
- Старые основные экраны убраны из product flow.
- Созданы слои `PermissionsLayer`, `NotificationsLayer`, `StorageLayer`, `WatchLayer`, `GpsLayer`, `BootLayer`, `ProfileLayer`.
- `TimeHelper` используется для stale-check, timestamp formatting и next-run logic.
- `RuntimeDataCore` вынесен как общий collector path между foreground и headless runtime.
- Android Health Connect bridge подключён для heart rate, SpO2, steps и calories runtime-read.
- Android Health Connect bridge локально прочитал и выгрузил pulse из Mi Fitness (`com.xiaomi.wearable`) на Redmi Note 8T.
- Watch route поддерживает отдельные source adapters: Health Connect, Xiaomi Wearable SDK placeholder, Haylou/FitCloud SDK, Zepp SDK placeholder/internal adapter; generic BLE не является основным Xiaomi UI flow.
- Upload отправляет location, health, snapshots и runtime logs на `/api/mobile/*`.
- Runtime logs переведены в SQLite outbox `runtime_log_samples`; upload оставляет успешные строки локально как `uploaded`.
- Runtime log events отправляются с датами, `tags` и `context`; чувствительные ключи/headers редактируются до записи и upload.
- Local outbox rows получают `sourceAppVersion/sourceAppPackageName` при записи, а upload chunks не смешивают разные версии приложения.
- Top-right app/version badge открывает app-owned окно `Логи` с runtime/device/GPS/health diagnostics, upload filters и runtime-log clear без удаления GPS/Health/device-state rows.
- Lower-left sync/status control открывает status/update sheet; app-update operational UX вынесен из `Профиль`.
- Product screens очищены от duplicated raw/log lists, используют expandable sections, а empty data-only groups визуально muted и не раскрываются.
- App UI поддерживает light/dark темы и автоматически следует системной теме через `ThemeMode.system`.
- Общие UI-поверхности используют `AppThemeColors`: shell, product panels, layer sections, form fields, bottom nav, permission center, status/update sheet, chart sheet и web APK strip.
- App auto-update сбрасывает состояние после установленного server build, проверяет свежую metadata перед ручной установкой, показывает live progress и защищён от повторного prompt-loop для того же APK.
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
