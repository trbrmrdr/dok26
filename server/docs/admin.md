# Server admin

Админка нужна как рабочий инструмент разработки и диагностики телефона, часов, GPS, health и upload.

## Текущая модель

Device detail screen показывает:

- карточку устройства;
- data scope: `single`, `linked`, `owner`;
- фильтры по device record, app version, package и status;
- компактный device summary;
- phone configuration editor без raw JSON, с текущим server config, draft-состоянием, read-only phone-reported switches и индикатором несохранённых изменений;
- diagnostic window с общим `from/to`, map/timeline, табами GPS/health/runtime/snapshots, выделением строк/timeline-сектора и inspector.

Старые отдельные блоки device detail больше не используются: нижний GPS map, отдельные таблицы location/health/runtime/snapshots, старые графики и общий raw JSON удалены с экрана. Диагностические данные по конкретному устройству читаются через diagnostic window. Конфигурация телефона управляется отдельным UI-редактором без сырого JSON.

Sidebar разделён на две рабочие зоны:

- `Управление` - `Only device`, `Devices`, `Users`, `Device Keys`, `Sync Cursors`;
- `Логи / данные` - `Location Chunks`, `Health Chunks`, `Runtime Log Chunks`, `Device Snapshots`, `Diagnostics Latest`, `Latest Location`.

`Only device` - быстрый список физических устройств, а не сырых строк `devices`. Сервер группирует строки по `client_device_id`, если он есть, иначе по owner + device kind + platform + vendor + model; внутри группы показывает последнюю строку как representative и выводит количество связанных строк/stable keys/app versions/packages. Клик по строке открывает тот же device detail screen. `Devices` остаётся полным CRUD/resources входом. Остальные таблицы работают как обычные CRUD/resources: выбор колонок, фильтры, общий `Search`, сортировка, export, редактирование и удаление для writable таблиц. Read-model таблицы `Diagnostics Latest` и `Latest Location` доступны только для списка/просмотра.

В `Phone configuration` module-флаги `GPS`, `Health Connect`, `BLE/watch`, `Upload`, `App update`, `Auto download`, `Auto install` не редактируются как серверная команда. Админка показывает их read-only из последнего `device_snapshots.location_state/app_state`, когда телефон уже прислал эти поля. `Send custom notice` остаётся управляемым серверным действием.

Для построчного чтения runtime logs используется `GET /admin-api/devices/:deviceId/runtime-events`. Endpoint разворачивает `runtime_log_chunks.events`, возвращает `data` + `total`, выставляет `X-Total-Count`/`Content-Range` и поддерживает фильтры `from`, `to`, `level`, `scopeFilter`/`eventScope`, `tag`, `text`, `operation`, `stage`, `result`, `appVersion`, `packageName`, `sourceDeviceId`.

В diagnostic window runtime events не загружаются целиком. Таблица `Runtime events` берёт первую страницу вместе с окном диагностики и дозагружает следующие страницы через `/runtime-events` при прокрутке вниз, сохраняя текущий `from/to` и data scope.

Для единого окна диагностики сервер также отдаёт `GET /admin-api/devices/:deviceId/diagnostic-window`: GPS chunks/points, health samples, runtime events и snapshots в одном time range.

Diagnostic window показывает transfer timestamps для разбора задержек: `measured`/`time`, `local recv`, `sent`, `server recv`, `listed`. `listed` - время формирования admin API ответа, не поле хранения.

В diagnostic window выделение строк может начинаться из GPS coordinates, GPS chunks, health samples, runtime events или snapshots. Plain click выбирает строку, Ctrl/Cmd-click добавляет или убирает строку, Shift-click выбирает диапазон внутри активной таблицы. Активное выделение задаёт временной диапазон для подсветки остальных таблиц, timeline/map и inspector raw JSON.

Timeline поддерживает два режима:

- `Recorded on phone` - ось строится по времени измерения/записи на телефоне.
- `Transfer / received` - ось строится по local receive/client sent/server receive/listed timestamps; маркеры одного потока рисуются от полупрозрачного к непрозрачному, чтобы видеть прохождение данных по цепочке.

Переключатель режима находится внутри самого timeline: включено - ось X показывает время записи на телефоне, выключено - время прихода/передачи.

По умолчанию diagnostic window грузит bounded preview, чтобы не подвесить админку на больших устройствах. `Loaded span` - это фактический min/max временной диапазон среди уже загруженных строк; кнопка возвращает календарь `from/to` к этому диапазону. Для тяжёлой диагностики есть явные действия:

- `Load full date range` - сначала вызывает `/diagnostic-window-counts` для текущего `from/to`, показывает количество строк по источникам и спрашивает подтверждение, затем грузит все источники страницами через `/diagnostic-window-source`;
- `Load selected timeline range` - становится активной после выделения сектора мышкой на timeline, считает строки только за выбранный сектор и после подтверждения грузит страницы только за этот сектор.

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

По умолчанию diagnostic window показывает историю всех app versions вместе. Если выбран `appVersion`, сервер фильтрует GPS chunks/points, health samples, runtime events и snapshots по source app version конкретного chunk/snapshot, а для legacy rows без source fields применяет fallback к текущему `devices.app_version`. Список доступных app versions/package names приходит из source chunks/snapshots и текущей карточки устройства.

## Что нельзя делать автоматически

- Не переписывать старые rows без явной миграции.
- Не удалять duplicate devices автоматически, если есть риск потерять историю.
- Не считать version/package основанием для новой identity при обычном обновлении приложения.
