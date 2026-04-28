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
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  external_user_key TEXT,
  role VARCHAR(20) NOT NULL DEFAULT 'ward' CHECK (role IN ('ward','watcher','doctor','admin')),
  display_name TEXT,
  first_name TEXT,
  last_name TEXT,
  phone TEXT,
  phone_label TEXT,
  email TEXT,
  telegram_id BIGINT,
  language_code VARCHAR(10) DEFAULT 'ru',
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','blocked','pending')),
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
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
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE,
  device_kind VARCHAR(24) NOT NULL DEFAULT 'phone' CHECK (device_kind IN ('phone','watch','health_layer','vendor_bridge','unknown')),
  platform VARCHAR(16) NOT NULL DEFAULT 'unknown' CHECK (platform IN ('android','ios','web','server','unknown')),
  stable_device_key TEXT NOT NULL,
  client_device_id TEXT,
  app_install_id TEXT,
  label TEXT,
  vendor TEXT,
  model TEXT,
  os_version TEXT,
  app_version TEXT,
  package_name TEXT,
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','disabled','lost','debug')),
  capabilities JSONB NOT NULL DEFAULT '{}'::jsonb,
  permission_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  last_seen_at TIMESTAMPTZ,
  last_location_at TIMESTAMPTZ,
  last_health_at TIMESTAMPTZ,
  last_log_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_devices_stable_device_key ON dok26.devices(stable_device_key);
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
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  key_type VARCHAR(20) NOT NULL DEFAULT 'install' CHECK (key_type IN ('install','dev_shared','api')),
  key_prefix TEXT NOT NULL,
  key_hash TEXT NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','revoked')),
  last_used_at TIMESTAMPTZ,
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, key_hash)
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
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  sync_scope VARCHAR(24) NOT NULL CHECK (sync_scope IN ('location','health','runtime_logs','device_state','alerts')),
  cursor_value TEXT,
  pending_count INTEGER NOT NULL DEFAULT 0,
  last_uploaded_at TIMESTAMPTZ,
  last_success_at TIMESTAMPTZ,
  last_error TEXT,
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, sync_scope)
);

CREATE INDEX IF NOT EXISTS idx_sync_cursors_device_id ON dok26.sync_cursors(device_id);

DROP TRIGGER IF EXISTS update_sync_cursors_updated_at ON dok26.sync_cursors;
CREATE TRIGGER update_sync_cursors_updated_at BEFORE UPDATE ON dok26.sync_cursors
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- GPS chunks: максимум 30 точек в одной записи. Для карты сервер отдаёт path_geojson и bbox без PostGIS-зависимости.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.location_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  chunk_key TEXT NOT NULL,
  source_adapter_id TEXT NOT NULL DEFAULT 'gps',
  recorded_start_at TIMESTAMPTZ NOT NULL,
  recorded_end_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  point_count SMALLINT NOT NULL CHECK (point_count BETWEEN 1 AND 30),
  first_latitude DECIMAL(10,7) NOT NULL,
  first_longitude DECIMAL(10,7) NOT NULL,
  last_latitude DECIMAL(10,7) NOT NULL,
  last_longitude DECIMAL(10,7) NOT NULL,
  min_accuracy_m DECIMAL(10,2),
  max_accuracy_m DECIMAL(10,2),
  bbox JSONB NOT NULL DEFAULT '{}'::jsonb,
  path_geojson JSONB NOT NULL DEFAULT '{}'::jsonb,
  points JSONB NOT NULL,
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, chunk_key)
);

CREATE INDEX IF NOT EXISTS idx_location_chunks_device_time
  ON dok26.location_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_location_chunks_owner_time
  ON dok26.location_chunks(owner_user_id, recorded_end_at DESC);

DROP TRIGGER IF EXISTS update_location_chunks_updated_at ON dok26.location_chunks;
CREATE TRIGGER update_location_chunks_updated_at BEFORE UPDATE ON dok26.location_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Health chunks: пульс/SpO2/steps/battery компактно, до 30 samples на передачу.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.health_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  chunk_key TEXT NOT NULL,
  source_adapter_id TEXT NOT NULL DEFAULT 'health_connect',
  recorded_start_at TIMESTAMPTZ NOT NULL,
  recorded_end_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  sample_count SMALLINT NOT NULL CHECK (sample_count BETWEEN 1 AND 30),
  samples JSONB NOT NULL,
  summary JSONB NOT NULL DEFAULT '{}'::jsonb,
  meta JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, chunk_key)
);

CREATE INDEX IF NOT EXISTS idx_health_chunks_device_time
  ON dok26.health_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_health_chunks_owner_time
  ON dok26.health_chunks(owner_user_id, recorded_end_at DESC);

DROP TRIGGER IF EXISTS update_health_chunks_updated_at ON dok26.health_chunks;
CREATE TRIGGER update_health_chunks_updated_at BEFORE UPDATE ON dok26.health_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Device snapshots: permissions/runtime/build state для удалённой диагностики без чтения миллиона логов.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.device_snapshots (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  snapshot_key TEXT NOT NULL,
  recorded_at TIMESTAMPTZ NOT NULL,
  runtime_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  permission_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  health_connect_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  location_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  app_state JSONB NOT NULL DEFAULT '{}'::jsonb,
  raw JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, snapshot_key)
);

CREATE INDEX IF NOT EXISTS idx_device_snapshots_device_time
  ON dok26.device_snapshots(device_id, recorded_at DESC);

DROP TRIGGER IF EXISTS update_device_snapshots_updated_at ON dok26.device_snapshots;
CREATE TRIGGER update_device_snapshots_updated_at BEFORE UPDATE ON dok26.device_snapshots
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Runtime logs chunks: до 30 событий в записи, чтобы удалённо понимать permission/Health Connect/GPS failures.
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS dok26.runtime_log_chunks (
  id TEXT PRIMARY KEY DEFAULT dok26.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES dok26.users(id) ON DELETE CASCADE,
  device_id TEXT NOT NULL REFERENCES dok26.devices(id) ON DELETE CASCADE,
  chunk_key TEXT NOT NULL,
  recorded_start_at TIMESTAMPTZ NOT NULL,
  recorded_end_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  event_count SMALLINT NOT NULL CHECK (event_count BETWEEN 1 AND 30),
  max_level VARCHAR(12) NOT NULL DEFAULT 'info' CHECK (max_level IN ('debug','info','warn','error','fatal')),
  scopes TEXT[] NOT NULL DEFAULT ARRAY[]::TEXT[],
  events JSONB NOT NULL,
  summary JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, chunk_key)
);

CREATE INDEX IF NOT EXISTS idx_runtime_log_chunks_device_time
  ON dok26.runtime_log_chunks(device_id, recorded_end_at DESC);
CREATE INDEX IF NOT EXISTS idx_runtime_log_chunks_owner_time
  ON dok26.runtime_log_chunks(owner_user_id, recorded_end_at DESC);

DROP TRIGGER IF EXISTS update_runtime_log_chunks_updated_at ON dok26.runtime_log_chunks;
CREATE TRIGGER update_runtime_log_chunks_updated_at BEFORE UPDATE ON dok26.runtime_log_chunks
  FOR EACH ROW EXECUTE FUNCTION dok26.update_updated_at_column();

-- #################################################################################################################
-- Map/diagnostic read models.
-- #################################################################################################################
CREATE OR REPLACE VIEW dok26.device_map_latest AS
SELECT
  d.id AS id,
  d.id AS device_id,
  d.owner_user_id,
  u.external_user_key,
  d.stable_device_key,
  d.device_kind,
  d.platform,
  d.label,
  d.vendor,
  d.model,
  d.app_version,
  d.status,
  d.permission_state,
  d.last_seen_at,
  lc.id AS latest_location_chunk_id,
  lc.recorded_end_at AS latest_location_at,
  lc.point_count AS latest_point_count,
  lc.last_latitude,
  lc.last_longitude,
  lc.max_accuracy_m,
  lc.bbox,
  lc.path_geojson,
  d.updated_at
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
  d.id AS id,
  d.id AS device_id,
  d.owner_user_id,
  d.stable_device_key,
  d.device_kind,
  d.platform,
  d.label,
  d.vendor,
  d.model,
  d.os_version,
  d.app_version,
  d.package_name,
  d.status,
  d.last_seen_at,
  d.last_location_at,
  d.last_health_at,
  d.last_log_at,
  ds.id AS latest_snapshot_id,
  ds.recorded_at AS latest_snapshot_at,
  ds.permission_state AS latest_permission_state,
  ds.health_connect_state AS latest_health_connect_state,
  ds.location_state AS latest_location_state,
  ds.runtime_state AS latest_runtime_state,
  hc.id AS latest_health_chunk_id,
  hc.recorded_end_at AS latest_health_at,
  hc.summary AS latest_health_summary,
  rlc.id AS latest_log_chunk_id,
  rlc.recorded_end_at AS latest_log_at,
  rlc.max_level AS latest_log_level,
  rlc.summary AS latest_log_summary,
  d.updated_at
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
