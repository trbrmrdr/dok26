CREATE SCHEMA IF NOT EXISTS dok26;

CREATE SEQUENCE IF NOT EXISTS dok26.id_seq START 1;

CREATE OR REPLACE FUNCTION dok26.short_id() RETURNS TEXT AS $$
DECLARE
    alphabet TEXT := '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    base INTEGER := 36;
    num BIGINT;
    result TEXT := '';
    remainder INTEGER;
BEGIN
    num := nextval('dok26.id_seq');

    IF num = 0 THEN
        result := '0';
    ELSE
        WHILE num > 0 LOOP
            remainder := num % base;
            result := substring(alphabet FROM (remainder + 1) FOR 1) || result;
            num := num / base;
        END LOOP;
    END IF;

    WHILE length(result) < 6 LOOP
        result := '0' || result;
    END LOOP;

    RETURN result;
END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION dok26.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- #################################################################################################################
-- MVP users: минимальная сущность владельца/пациента. Старые поля оставлены совместимыми, core-key теперь external_user_key.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.users (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- короткий серверный id, приложение его не генерирует
  external_user_key TEXT, -- внешний/локальный ключ пользователя, если клиент уже умеет его стабильно хранить
  role VARCHAR(20) NOT NULL DEFAULT 'ward' CHECK (role IN ('ward','watcher','doctor','admin')), -- роль: наблюдаемый, watcher, врач, админ
  display_name TEXT, -- имя для UI и админки
  first_name TEXT, -- опционально: имя
  last_name TEXT, -- опционально: фамилия
  phone TEXT, -- телефон пользователя, если есть
  phone_label TEXT, -- человекочитаемое описание телефона, например "Honor Magic V2"
  email TEXT, -- email, если появится web/login
  telegram_id BIGINT, -- резерв под Telegram-уведомления/логин
  language_code VARCHAR(10) DEFAULT 'ru', -- язык интерфейса/сообщений
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','blocked','pending')), -- enabled/blocked/pending
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие расширения, не core-фильтры
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда запись создана на сервере
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP -- когда запись последний раз менялась
);

ALTER TABLE dok26.users ADD COLUMN IF NOT EXISTS external_user_key TEXT;
ALTER TABLE dok26.users ADD COLUMN IF NOT EXISTS phone_label TEXT;
ALTER TABLE dok26.users ADD COLUMN IF NOT EXISTS meta JSONB NOT NULL DEFAULT '{}'::jsonb;

CREATE UNIQUE INDEX IF NOT EXISTS idx_users_external_user_key
  ON dok26.users(external_user_key)
  WHERE external_user_key IS NOT NULL;

DROP TRIGGER IF EXISTS update_users_updated_at ON dok26.users;
CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON dok26.users
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Devices: телефон, часы, Health Connect virtual-device или vendor bridge. stable_device_key связывает переустановки/перепривязки.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.devices (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- короткий серверный device id, отдаём клиенту после регистрации
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE, -- чей это телефон/часы/health source
  device_kind VARCHAR(24) NOT NULL DEFAULT 'phone' CHECK (device_kind IN ('phone','watch','health_layer','vendor_bridge','unknown')), -- тип источника; не identity, только фильтр/диагностика
  platform VARCHAR(16) NOT NULL DEFAULT 'unknown' CHECK (platform IN ('android','ios','web','server','unknown')), -- платформа, чтобы понимать permission/runtime правила
  stable_device_key TEXT NOT NULL, -- стабильный hash-key установки/устройства внутри нашей системы
  client_device_id TEXT, -- внешний id устройства от клиента/ОС/vendor, если безопасно доступен
  app_install_id TEXT, -- id установки приложения, созданный один раз на первом запуске
  label TEXT, -- короткое имя в UI, например "Honor Magic V2 Alexandr"
  vendor TEXT, -- производитель: HONOR, Apple, Xiaomi
  model TEXT, -- модель: VER-N49, iPhone, watch model
  os_version TEXT, -- версия ОС для диагностики permission bugs
  app_version TEXT, -- версия приложения, чтобы понимать на каком билде проблема
  package_name TEXT, -- Android/iOS bundle id
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','disabled','lost','debug')), -- состояние устройства в системе
  capabilities JSONB NOT NULL DEFAULT '{}'::jsonb, -- что умеет источник: gps, health_connect, ble и т.п.
  permission_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- последний компактный снимок разрешений
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие device/build details без расширения схемы
  last_seen_at TIMESTAMPTZ, -- последний контакт телефона с сервером
  last_location_at TIMESTAMPTZ, -- последний GPS chunk
  last_health_at TIMESTAMPTZ, -- последний health chunk
  last_log_at TIMESTAMPTZ, -- последний runtime log chunk
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда устройство создано на сервере
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP -- когда карточка устройства обновлялась
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_devices_stable_device_key ON dok26.devices(stable_device_key);
CREATE INDEX IF NOT EXISTS idx_devices_app_install_id
  ON dok26.devices(app_install_id)
  WHERE app_install_id IS NOT NULL;
CREATE INDEX IF NOT EXISTS idx_devices_owner_user_id ON dok26.devices(owner_user_id);
CREATE INDEX IF NOT EXISTS idx_devices_last_seen_at ON dok26.devices(last_seen_at DESC);

DROP TRIGGER IF EXISTS update_devices_updated_at ON dok26.devices;
CREATE TRIGGER update_devices_updated_at BEFORE UPDATE ON dok26.devices
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

COMMENT ON TABLE dok26.devices IS
  'Единая таблица источников данных: телефон, часы, Health Connect virtual-device или vendor bridge.';
COMMENT ON COLUMN dok26.devices.id IS
  'Короткий серверный id. Его создаёт БД через dok26.short_id(); приложение не должно пытаться генерировать это значение.';
COMMENT ON COLUMN dok26.devices.device_kind IS
  'Классификатор источника данных: phone/watch/health_layer/vendor_bridge. Не участвует в уникальности и не является identity; нужен только для фильтров, диагностики и выбора обработчика.';
COMMENT ON COLUMN dok26.devices.stable_device_key IS
  'Стабильный ключ устройства внутри нашей системы. Можно передать явно или вывести как wgdev_ + sha256(watch_guard_device_v1|platform|package|vendor|model|appInstallId/clientDeviceId).';
COMMENT ON COLUMN dok26.devices.app_install_id IS
  'Локальный id установки приложения. Создаётся на первом запуске и хранится локально; это основной seed для stable_device_key, если физический device id недоступен.';
COMMENT ON COLUMN dok26.devices.client_device_id IS
  'Опциональный id устройства от клиента/ОС/vendor layer. Используется как fallback seed для stable_device_key.';

-- #################################################################################################################
-- Device keys: как сервер принимает dev/prod ключи телефона. key_hash хранит sha256, key_prefix нужен для удалённой диагностики.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.device_keys (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id записи ключа
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- к какому устройству относится ключ
  key_type VARCHAR(20) NOT NULL DEFAULT 'install' CHECK (key_type IN ('install','dev_shared','api')), -- install/dev/api ключ
  key_prefix TEXT NOT NULL, -- первые символы для отладки без раскрытия секрета
  key_hash TEXT NOT NULL, -- sha256 полного ключа, сам ключ не храним
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','revoked')), -- можно отозвать ключ
  last_used_at TIMESTAMPTZ, -- когда ключ последний раз использовался
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие детали выпуска ключа
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда ключ создан
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда ключ менялся
  UNIQUE (device_id, key_hash) -- один и тот же ключ не дублируем
);

CREATE INDEX IF NOT EXISTS idx_device_keys_device_id ON dok26.device_keys(device_id);
CREATE INDEX IF NOT EXISTS idx_device_keys_key_prefix ON dok26.device_keys(key_prefix);

DROP TRIGGER IF EXISTS update_device_keys_updated_at ON dok26.device_keys;
CREATE TRIGGER update_device_keys_updated_at BEFORE UPDATE ON dok26.device_keys
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Sync cursors: compact state по потокам upload/download, без отдельной строки на каждый sample.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.sync_cursors (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id cursor-записи
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- устройство, чей поток синка отслеживаем
  sync_scope VARCHAR(24) NOT NULL CHECK (sync_scope IN ('location','health','runtime_logs','device_state','alerts')), -- какой поток: gps/health/logs/state/alerts
  cursor_value TEXT, -- последний успешно принятый chunk_key или клиентский cursor
  pending_count INTEGER NOT NULL DEFAULT 0, -- сколько клиент считает неотправленным, если сообщает
  last_uploaded_at TIMESTAMPTZ, -- последняя попытка upload
  last_success_at TIMESTAMPTZ, -- последний успешный upload
  last_error TEXT, -- последняя ошибка синка
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие sync details
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда cursor обновлялся
  UNIQUE (device_id, sync_scope) -- один cursor на устройство и поток
);

CREATE INDEX IF NOT EXISTS idx_sync_cursors_device_id ON dok26.sync_cursors(device_id);

DROP TRIGGER IF EXISTS update_sync_cursors_updated_at ON dok26.sync_cursors;
CREATE TRIGGER update_sync_cursors_updated_at BEFORE UPDATE ON dok26.sync_cursors
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- GPS chunks: максимум 30 точек в одной записи. Для карты сервер отдаёт path_geojson и bbox без PostGIS-зависимости.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.location_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id GPS chunk
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE, -- владелец/пациент для быстрых выборок
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- телефон/источник, который прислал GPS
  chunk_key TEXT NOT NULL, -- идемпотентный ключ пакета; повтор не создаёт дубль
  source_adapter_id TEXT NOT NULL DEFAULT 'gps', -- источник внутри приложения: gps_only, geolocator, vendor и т.п.
  source_app_version TEXT, -- версия приложения, которая записала этот GPS chunk
  source_package_name TEXT, -- package/bundle приложения, которое записало этот GPS chunk
  recorded_start_at TIMESTAMPTZ NOT NULL, -- время первой точки в пакете
  recorded_end_at TIMESTAMPTZ NOT NULL, -- время последней точки в пакете
  client_sent_at TIMESTAMPTZ, -- когда клиент начал отправку пакета на сервер
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда сервер получил пакет
  point_count SMALLINT NOT NULL CHECK (point_count BETWEEN 1 AND 30), -- размер чанка, максимум 30 точек
  first_latitude DECIMAL(10,7) NOT NULL, -- первая latitude для быстрого просмотра
  first_longitude DECIMAL(10,7) NOT NULL, -- первая longitude для быстрого просмотра
  last_latitude DECIMAL(10,7) NOT NULL, -- последняя latitude, основная точка на карте
  last_longitude DECIMAL(10,7) NOT NULL, -- последняя longitude, основная точка на карте
  min_accuracy_m DECIMAL(10,2), -- лучшая точность в пакете
  max_accuracy_m DECIMAL(10,2), -- худшая точность в пакете
  bbox JSONB NOT NULL DEFAULT '{}'::jsonb, -- bounding box: minLat/minLon/maxLat/maxLon
  path_geojson JSONB NOT NULL DEFAULT '{}'::jsonb, -- готовая LineString геометрия без PostGIS
  points JSONB NOT NULL, -- компактные точки: t, lat, lon, acc, provider, speed, altitude
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие GPS details
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk создан
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk обновлён повторной отправкой
  UNIQUE (device_id, chunk_key) -- защита от дублей при retry
);

ALTER TABLE dok26.location_chunks ADD COLUMN IF NOT EXISTS source_app_version TEXT;
ALTER TABLE dok26.location_chunks ADD COLUMN IF NOT EXISTS source_package_name TEXT;
ALTER TABLE dok26.location_chunks ADD COLUMN IF NOT EXISTS client_sent_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_location_chunks_device_time
  ON dok26.location_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_location_chunks_owner_time
  ON dok26.location_chunks(owner_user_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_location_chunks_device_app_version_time
  ON dok26.location_chunks(device_id, source_app_version, recorded_end_at DESC)
  WHERE source_app_version IS NOT NULL;

DROP TRIGGER IF EXISTS update_location_chunks_updated_at ON dok26.location_chunks;
CREATE TRIGGER update_location_chunks_updated_at BEFORE UPDATE ON dok26.location_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Health chunks: пульс/SpO2/steps/battery компактно, до 30 samples на передачу.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.health_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id health chunk
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE, -- владелец/пациент
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- Health Connect/часы/телефонный источник
  chunk_key TEXT NOT NULL, -- идемпотентный ключ health пакета
  source_adapter_id TEXT NOT NULL DEFAULT 'health_connect', -- health_connect, android_health_layer, zepp_app_sdk, ble, vendor_cloud и т.п.
  source_app_version TEXT, -- версия приложения, которая записала этот health chunk
  source_package_name TEXT, -- package/bundle приложения, которое записало этот health chunk
  recorded_start_at TIMESTAMPTZ NOT NULL, -- время первого sample
  recorded_end_at TIMESTAMPTZ NOT NULL, -- время последнего sample
  client_sent_at TIMESTAMPTZ, -- когда клиент начал отправку пакета на сервер
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда сервер получил пакет
  sample_count SMALLINT NOT NULL CHECK (sample_count BETWEEN 1 AND 30), -- размер чанка, максимум 30 samples
  samples JSONB NOT NULL, -- compact samples: t, hr, spo2, steps, battery, source
  summary JSONB NOT NULL DEFAULT '{}'::jsonb, -- latest values/counts для быстрых экранов
  meta JSONB NOT NULL DEFAULT '{}'::jsonb, -- редкие health/source details
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk создан
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk обновлён retry-запросом
  UNIQUE (device_id, chunk_key) -- защита от дублей
);

ALTER TABLE dok26.health_chunks ADD COLUMN IF NOT EXISTS source_app_version TEXT;
ALTER TABLE dok26.health_chunks ADD COLUMN IF NOT EXISTS source_package_name TEXT;
ALTER TABLE dok26.health_chunks ADD COLUMN IF NOT EXISTS client_sent_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_health_chunks_device_time
  ON dok26.health_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_health_chunks_owner_time
  ON dok26.health_chunks(owner_user_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_health_chunks_device_app_version_time
  ON dok26.health_chunks(device_id, source_app_version, recorded_end_at DESC)
  WHERE source_app_version IS NOT NULL;

DROP TRIGGER IF EXISTS update_health_chunks_updated_at ON dok26.health_chunks;
CREATE TRIGGER update_health_chunks_updated_at BEFORE UPDATE ON dok26.health_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Device snapshots: permissions/runtime/build state для удалённой диагностики без чтения миллиона логов.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.device_snapshots (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id snapshot
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE, -- владелец для диагностики по человеку
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- устройство, чей state снят
  snapshot_key TEXT NOT NULL, -- идемпотентный ключ снимка
  source_app_version TEXT, -- версия приложения, которая записала snapshot
  source_package_name TEXT, -- package/bundle приложения, которое записало snapshot
  recorded_at TIMESTAMPTZ NOT NULL, -- когда телефон снял snapshot
  client_sent_at TIMESTAMPTZ, -- когда клиент начал отправку snapshot на сервер
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда сервер получил snapshot
  runtime_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- headless/service/watch-loop состояние
  permission_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- location/bluetooth/notifications/health permissions
  health_connect_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- granted/missing/sdk/provider состояния Health Connect
  location_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- GPS service, background access, latest accuracy
  app_state JSONB NOT NULL DEFAULT '{}'::jsonb, -- route/build/app lifecycle details
  raw JSONB NOT NULL DEFAULT '{}'::jsonb, -- полный сырой debug payload, если нужно разобрать позже
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда snapshot создан на сервере
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда snapshot обновлён retry-запросом
  UNIQUE (device_id, snapshot_key) -- защита от дублей
);

ALTER TABLE dok26.device_snapshots ADD COLUMN IF NOT EXISTS source_app_version TEXT;
ALTER TABLE dok26.device_snapshots ADD COLUMN IF NOT EXISTS source_package_name TEXT;
ALTER TABLE dok26.device_snapshots ADD COLUMN IF NOT EXISTS client_sent_at TIMESTAMPTZ;
ALTER TABLE dok26.device_snapshots ADD COLUMN IF NOT EXISTS received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP;

CREATE INDEX IF NOT EXISTS idx_device_snapshots_device_time
  ON dok26.device_snapshots(device_id, recorded_at DESC);
CREATE INDEX IF NOT EXISTS idx_device_snapshots_device_app_version_time
  ON dok26.device_snapshots(device_id, source_app_version, recorded_at DESC)
  WHERE source_app_version IS NOT NULL;

DROP TRIGGER IF EXISTS update_device_snapshots_updated_at ON dok26.device_snapshots;
CREATE TRIGGER update_device_snapshots_updated_at BEFORE UPDATE ON dok26.device_snapshots
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Runtime logs chunks: до 30 событий в записи, чтобы удалённо понимать permission/Health Connect/GPS failures.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.runtime_log_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(), -- id log chunk
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE, -- владелец для отладки по человеку
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE, -- устройство, которое прислало logs
  chunk_key TEXT NOT NULL, -- идемпотентный ключ log пакета
  source_app_version TEXT, -- версия приложения, которая записала log chunk
  source_package_name TEXT, -- package/bundle приложения, которое записало log chunk
  recorded_start_at TIMESTAMPTZ NOT NULL, -- время первого события
  recorded_end_at TIMESTAMPTZ NOT NULL, -- время последнего события
  client_sent_at TIMESTAMPTZ, -- когда клиент начал отправку log chunk на сервер
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда сервер получил logs
  event_count SMALLINT NOT NULL CHECK (event_count BETWEEN 1 AND 30), -- размер чанка, максимум 30 событий
  max_level VARCHAR(12) NOT NULL DEFAULT 'info' CHECK (max_level IN ('debug','info','warn','error','fatal')), -- максимальная серьёзность в пакете
  scopes TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[], -- быстрый список областей: perm, gps, bg, health_connect
  events JSONB NOT NULL, -- compact events: t, level, scope, message, context
  summary JSONB NOT NULL DEFAULT '{}'::jsonb, -- first/last message, warn/error counts
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk создан
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- когда chunk обновлён retry-запросом
  UNIQUE (device_id, chunk_key) -- защита от дублей
);

ALTER TABLE dok26.runtime_log_chunks ADD COLUMN IF NOT EXISTS source_app_version TEXT;
ALTER TABLE dok26.runtime_log_chunks ADD COLUMN IF NOT EXISTS source_package_name TEXT;
ALTER TABLE dok26.runtime_log_chunks ADD COLUMN IF NOT EXISTS client_sent_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_runtime_log_chunks_device_time
  ON dok26.runtime_log_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_runtime_log_chunks_owner_time
  ON dok26.runtime_log_chunks(owner_user_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_runtime_log_chunks_device_app_version_time
  ON dok26.runtime_log_chunks(device_id, source_app_version, recorded_end_at DESC)
  WHERE source_app_version IS NOT NULL;

DROP TRIGGER IF EXISTS update_runtime_log_chunks_updated_at ON dok26.runtime_log_chunks;
CREATE TRIGGER update_runtime_log_chunks_updated_at BEFORE UPDATE ON dok26.runtime_log_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Map/diagnostic read models.
-- #################################################################################################################
CREATE OR REPLACE VIEW dok26.device_map_latest AS
SELECT
  d.id AS id, -- react-admin id этой строки
  d.id AS device_id, -- id устройства для API/details
  d.owner_user_id, -- владелец/пациент
  u.external_user_key, -- внешний user key для сопоставления с клиентом
  d.stable_device_key, -- стабильный ключ устройства внутри нашей системы
  d.device_kind, -- phone/watch/health_layer/vendor_bridge
  d.platform, -- android/ios/web
  d.label, -- имя устройства для UI
  d.vendor, -- производитель
  d.model, -- модель
  d.app_version, -- версия приложения на устройстве
  d.status, -- enabled/disabled/lost/debug
  d.permission_state, -- последний compact permission state
  d.last_seen_at, -- последний контакт устройства с сервером
  lc.id AS latest_location_chunk_id, -- последний GPS chunk
  lc.recorded_end_at AS latest_location_at, -- время последней GPS точки
  lc.point_count AS latest_point_count, -- сколько точек в последнем chunk
  lc.last_latitude, -- latitude последней точки для маркера
  lc.last_longitude, -- longitude последней точки для маркера
  lc.max_accuracy_m, -- худшая accuracy в последнем chunk
  lc.bbox, -- границы chunk для карты
  lc.path_geojson, -- LineString для отрисовки пути
  d.updated_at -- когда карточка устройства менялась
FROM dok26.devices d
JOIN dok26.users u ON u.id = d.owner_user_id
LEFT JOIN LATERAL (
  SELECT *
  FROM dok26.location_chunks item
  WHERE item.device_id = d.id
  ORDER BY item.recorded_end_at DESC
  LIMIT 1
) lc ON TRUE;

CREATE OR REPLACE VIEW dok26.device_diagnostics_latest AS
SELECT
  d.id AS id, -- react-admin id этой строки
  d.id AS device_id, -- id устройства для drill-down
  d.owner_user_id, -- владелец/пациент
  d.stable_device_key, -- стабильный ключ установки/устройства
  d.device_kind, -- тип источника данных
  d.platform, -- платформа, важна для permission rules
  d.label, -- имя устройства в UI
  d.vendor, -- производитель
  d.model, -- модель
  d.os_version, -- версия ОС
  d.app_version, -- версия приложения
  d.package_name, -- package/bundle id
  d.status, -- состояние устройства в системе
  d.last_seen_at, -- последний контакт с сервером
  d.last_location_at, -- последний GPS upload
  d.last_health_at, -- последний health upload
  d.last_log_at, -- последний log upload
  ds.id AS latest_snapshot_id, -- последний permission/runtime snapshot
  ds.recorded_at AS latest_snapshot_at, -- когда snapshot снят на телефоне
  ds.permission_state AS latest_permission_state, -- последние разрешения
  ds.health_connect_state AS latest_health_connect_state, -- granted/missing Health Connect
  ds.location_state AS latest_location_state, -- location/background/service state
  ds.runtime_state AS latest_runtime_state, -- foreground/headless/watch-loop state
  hc.id AS latest_health_chunk_id, -- последний health chunk
  hc.recorded_end_at AS latest_health_at, -- время последнего health sample
  hc.summary AS latest_health_summary, -- latest HR/SpO2/steps/battery counts
  rlc.id AS latest_log_chunk_id, -- последний log chunk
  rlc.recorded_end_at AS latest_log_at, -- время последнего log event
  rlc.max_level AS latest_log_level, -- максимальный уровень в последнем log chunk
  rlc.summary AS latest_log_summary, -- компактное summary логов
  d.updated_at, -- когда карточка устройства менялась
  ds.app_state AS latest_app_state -- app sync/upload/server policy state
FROM dok26.devices d
LEFT JOIN LATERAL (
  SELECT * FROM dok26.device_snapshots item
  WHERE item.device_id = d.id
  ORDER BY item.recorded_at DESC
  LIMIT 1
) ds ON TRUE
LEFT JOIN LATERAL (
  SELECT * FROM dok26.health_chunks item
  WHERE item.device_id = d.id
  ORDER BY item.recorded_end_at DESC
  LIMIT 1
) hc ON TRUE
LEFT JOIN LATERAL (
  SELECT * FROM dok26.runtime_log_chunks item
  WHERE item.device_id = d.id
  ORDER BY item.recorded_end_at DESC
  LIMIT 1
) rlc ON TRUE;
