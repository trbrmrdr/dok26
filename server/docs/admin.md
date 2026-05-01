# Server admin

Админка нужна как рабочий инструмент разработки и диагностики телефона, часов, GPS, health и upload.

## Текущая модель

Device detail screen показывает:

- карточку устройства;
- data scope: `single`, `linked`, `owner`;
- фильтры по device record, app version, package и status;
- recent GPS chunks;
- health chart;
- location map;
- runtime log chunks;
- device snapshots.

## Linked scope

Один физический телефон может появиться в БД как несколько `devices` rows:

- debug/release build;
- app reinstall;
- changed package/storage;
- старые версии APK;
- stale registration recovery.

Поэтому админка поддерживает scope:

- `single` - только выбранный `device_id`;
- `linked` - устройства того же владельца и похожей физической подписи;
- `owner` - все devices владельца/profile.

`app_version` и `package_name` являются diagnostic filters, а не identity boundaries.

## Что нельзя делать автоматически

- Не переписывать старые rows без явной миграции.
- Не удалять duplicate devices автоматически, если есть риск потерять историю.
- Не считать version/package основанием для новой identity при обычном обновлении приложения.

## Следующая диагностическая линия

Активная задача по полным runtime logs и диагностическому окну лежит в:

- `docs/logs/2026-04-30-device-identity-runtime-logs-admin-diagnostics.md`
- `docs/logs/device-diagnostics-runtime-logs/00_overview.md`

После реализации stable rules нужно перенести сюда.
