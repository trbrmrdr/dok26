CREATE SCHEMA IF NOT EXISTS watch_guard;

CREATE SEQUENCE IF NOT EXISTS watch_guard.id_seq START 1;

CREATE OR REPLACE FUNCTION watch_guard.short_id() RETURNS TEXT AS $$
DECLARE
    alphabet TEXT := '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ';
    base INTEGER := 36;
    num BIGINT;
    result TEXT := '';
    remainder INTEGER;
BEGIN
    num := nextval('watch_guard.id_seq');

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

CREATE OR REPLACE FUNCTION watch_guard.update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
  NEW.updated_at = CURRENT_TIMESTAMP;
  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

-- #################################################################################################################
-- Пользователи
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.users (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  role VARCHAR(20) NOT NULL DEFAULT 'ward' CHECK (role IN ('ward','watcher','doctor','admin')),
  first_name VARCHAR(255),
  last_name VARCHAR(255),
  display_name VARCHAR(255),
  phone VARCHAR(32),
  email VARCHAR(255),
  telegram_id BIGINT UNIQUE,
  language_code VARCHAR(10) DEFAULT 'ru',
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','blocked','pending')),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER update_users_updated_at BEFORE UPDATE ON watch_guard.users
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();

-- #################################################################################################################
-- Связи доверия
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.trust_links (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  subject_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  watcher_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  relation_type VARCHAR(20) NOT NULL CHECK (relation_type IN ('parent','guardian','doctor','trusted')),
  can_view_vitals BOOLEAN DEFAULT TRUE,
  can_view_location BOOLEAN DEFAULT TRUE,
  can_receive_alerts BOOLEAN DEFAULT TRUE,
  can_call BOOLEAN DEFAULT TRUE,
  status VARCHAR(20) NOT NULL DEFAULT 'enabled' CHECK (status IN ('enabled','disabled','invited')),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (subject_user_id, watcher_user_id)
);

CREATE INDEX IF NOT EXISTS idx_trust_links_subject_user_id ON watch_guard.trust_links(subject_user_id);
CREATE INDEX IF NOT EXISTS idx_trust_links_watcher_user_id ON watch_guard.trust_links(watcher_user_id);

CREATE TRIGGER update_trust_links_updated_at BEFORE UPDATE ON watch_guard.trust_links
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();

-- #################################################################################################################
-- Носимые устройства
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.wearable_devices (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  owner_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  source_type VARCHAR(24) NOT NULL CHECK (source_type IN ('healthkit','health_connect','vendor_cloud','manual')),
  vendor VARCHAR(64) NOT NULL,
  model VARCHAR(128),
  platform VARCHAR(20) CHECK (platform IN ('ios','android','wear_os','vendor_cloud','unknown')),
  external_user_id TEXT,
  external_device_id TEXT,
  external_device_key TEXT,
  sync_status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (sync_status IN ('pending','active','error','revoked','offline')),
  battery_pct DECIMAL(5,2),
  is_primary BOOLEAN DEFAULT FALSE,
  last_seen_at TIMESTAMP,
  last_sync_at TIMESTAMP,
  meta JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_wearable_devices_owner_user_id ON watch_guard.wearable_devices(owner_user_id);
CREATE INDEX IF NOT EXISTS idx_wearable_devices_source_type ON watch_guard.wearable_devices(source_type);

CREATE TRIGGER update_wearable_devices_updated_at BEFORE UPDATE ON watch_guard.wearable_devices
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();

-- #################################################################################################################
-- Состояния синхронизации
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.sync_states (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  device_id TEXT NOT NULL REFERENCES watch_guard.wearable_devices(id) ON DELETE CASCADE,
  sync_scope VARCHAR(24) NOT NULL CHECK (sync_scope IN ('vitals','location','sleep','activity','device')),
  cursor_value TEXT,
  last_pulled_at TIMESTAMP,
  last_pushed_at TIMESTAMP,
  last_success_at TIMESTAMP,
  last_error TEXT,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (device_id, sync_scope)
);

CREATE INDEX IF NOT EXISTS idx_sync_states_device_id ON watch_guard.sync_states(device_id);

CREATE TRIGGER update_sync_states_updated_at BEFORE UPDATE ON watch_guard.sync_states
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();

-- #################################################################################################################
-- Замеры сенсоров
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.sensor_samples (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  subject_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  device_id TEXT REFERENCES watch_guard.wearable_devices(id) ON DELETE SET NULL,
  external_sample_id TEXT,
  sample_type VARCHAR(32) NOT NULL CHECK (sample_type IN (
    'heart_rate_bpm',
    'spo2_pct',
    'heart_rate_variability_ms',
    'steps',
    'battery_pct',
    'device_online',
    'fall_event',
    'manual_event'
  )),
  measured_at TIMESTAMP NOT NULL,
  value_num DECIMAL(12,4),
  value_text VARCHAR(255),
  value_unit VARCHAR(32),
  sample_status VARCHAR(20) DEFAULT 'raw' CHECK (sample_status IN ('raw','derived','corrected')),
  source_quality VARCHAR(20) DEFAULT 'normal' CHECK (source_quality IN ('normal','estimated','low_confidence')),
  extra JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_sensor_samples_subject_type_time
  ON watch_guard.sensor_samples(subject_user_id, sample_type, measured_at DESC);

CREATE INDEX IF NOT EXISTS idx_sensor_samples_device_time
  ON watch_guard.sensor_samples(device_id, measured_at DESC);

-- #################################################################################################################
-- Геолокационные точки
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.location_samples (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  subject_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  device_id TEXT REFERENCES watch_guard.wearable_devices(id) ON DELETE SET NULL,
  measured_at TIMESTAMP NOT NULL,
  latitude DECIMAL(10,7) NOT NULL,
  longitude DECIMAL(10,7) NOT NULL,
  accuracy_m DECIMAL(10,2),
  speed_mps DECIMAL(10,3),
  altitude_m DECIMAL(10,2),
  bearing_deg DECIMAL(10,2),
  extra JSONB DEFAULT '{}'::jsonb,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_location_samples_subject_time
  ON watch_guard.location_samples(subject_user_id, measured_at DESC);

CREATE INDEX IF NOT EXISTS idx_location_samples_device_time
  ON watch_guard.location_samples(device_id, measured_at DESC);

-- #################################################################################################################
-- Тревоги
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.alerts (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  subject_user_id TEXT NOT NULL REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  device_id TEXT REFERENCES watch_guard.wearable_devices(id) ON DELETE SET NULL,
  trust_link_id TEXT REFERENCES watch_guard.trust_links(id) ON DELETE SET NULL,
  alert_type VARCHAR(32) NOT NULL CHECK (alert_type IN (
    'sos',
    'high_heart_rate',
    'low_heart_rate',
    'fall_detected',
    'device_offline',
    'battery_low',
    'geofence_exit'
  )),
  severity VARCHAR(16) NOT NULL DEFAULT 'warn' CHECK (severity IN ('info','warn','critical')),
  status VARCHAR(16) NOT NULL DEFAULT 'new' CHECK (status IN ('new','sent','acked','closed')),
  title VARCHAR(255),
  message TEXT,
  payload JSONB DEFAULT '{}'::jsonb,
  triggered_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  acked_at TIMESTAMP,
  acked_by_user_id TEXT REFERENCES watch_guard.users(id) ON DELETE SET NULL,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_alerts_subject_status_time
  ON watch_guard.alerts(subject_user_id, status, triggered_at DESC);

CREATE TRIGGER update_alerts_updated_at BEFORE UPDATE ON watch_guard.alerts
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();

-- #################################################################################################################
-- Медицинские карточки
-- #################################################################################################################
CREATE TABLE IF NOT EXISTS watch_guard.medical_cards (
  id TEXT PRIMARY KEY DEFAULT watch_guard.short_id(),
  subject_user_id TEXT NOT NULL UNIQUE REFERENCES watch_guard.users(id) ON DELETE CASCADE,
  birth_date DATE,
  sex VARCHAR(16) CHECK (sex IN ('male','female','other','unknown')),
  blood_type VARCHAR(8),
  allergies TEXT,
  diagnoses TEXT,
  medicines TEXT,
  doctor_name VARCHAR(255),
  doctor_phone VARCHAR(32),
  emergency_notes TEXT,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TRIGGER update_medical_cards_updated_at BEFORE UPDATE ON watch_guard.medical_cards
  FOR EACH ROW EXECUTE FUNCTION watch_guard.update_updated_at_column();
