#!/usr/bin/env bash
set -euo pipefail

DB_PATH="${1:-}"

if [[ -z "${DB_PATH}" ]]; then
  echo "Usage: $0 <haylou_db.sqlite>" >&2
  exit 1
fi

if [[ ! -f "${DB_PATH}" ]]; then
  echo "File not found: ${DB_PATH}" >&2
  exit 1
fi

if ! command -v sqlite3 >/dev/null 2>&1; then
  echo "sqlite3 is required" >&2
  exit 1
fi

echo "[tables]"
sqlite3 "${DB_PATH}" '.tables'
echo

echo "[row_counts]"
sqlite3 -header -column "${DB_PATH}" "
SELECT 'HEART_RATE_DATA_ENTITY' AS table_name, COUNT(*) AS cnt FROM HEART_RATE_DATA_ENTITY
UNION ALL
SELECT 'SP_O2_ENTITY', COUNT(*) FROM SP_O2_ENTITY
UNION ALL
SELECT 'STRESS_ENTITY', COUNT(*) FROM STRESS_ENTITY
UNION ALL
SELECT 'SLEEP_DATA_ENTITY', COUNT(*) FROM SLEEP_DATA_ENTITY
UNION ALL
SELECT 'STEP_DATA_ENTITY', COUNT(*) FROM STEP_DATA_ENTITY
UNION ALL
SELECT 'SPORT_ENTITY', COUNT(*) FROM SPORT_ENTITY
UNION ALL
SELECT 'GPS_FILE', COUNT(*) FROM GPS_FILE;
"
echo

echo "[bounded_device]"
sqlite3 -header -column "${DB_PATH}" "SELECT * FROM BOUNDED_DEVICE;"
echo

echo "[user_info]"
sqlite3 -header -column "${DB_PATH}" "
SELECT USER_ID, COUNTRY_CODE, NICK_NAME, DEVICE_TYPE, SEX, STEP_TARGET,
       KCAL_TARGET, SPORT_TIME_TARGET, WEIGHT, STATURE, BIRTH, AGE,
       SLEEP_TARGET, DISTANCE_TARGET
FROM USER_INFO;
"
echo

echo "[latest_heart_rate]"
sqlite3 -header -column "${DB_PATH}" "
SELECT RECORD_DATE, BLE_ADDRESS, MAX_HEART_RATE, MIN_HEART_RATE,
       AVERAGE_HEART_RATE,
       LENGTH(ITEMS) - LENGTH(REPLACE(ITEMS, ',', '')) + 1 AS item_slots,
       substr(ITEMS, 1, 160) AS items_prefix
FROM HEART_RATE_DATA_ENTITY
ORDER BY RECORD_DATE DESC
LIMIT 5;
"
echo

echo "[latest_steps]"
sqlite3 -header -column "${DB_PATH}" "
SELECT RECORD_DATE, BLE_ADDRESS, TOTAL_STEPS, TOTAL_DISTANCE, TOTAL_KCAL,
       TOTAL_TIME, DATA_SOURCE,
       LENGTH(ITEMS) - LENGTH(REPLACE(ITEMS, ',', '')) + 1 AS item_slots,
       substr(ITEMS, 1, 160) AS items_prefix
FROM STEP_DATA_ENTITY
ORDER BY RECORD_DATE DESC
LIMIT 5;
"
echo

echo "[latest_sport]"
sqlite3 -header -column "${DB_PATH}" "
SELECT START_TIME, END_TIME, BLE_ADDRESS, TYPE, DURATION, STEPS, CAL, DISTANCE,
       AVR_HEART_RATE, MAX_HEART_RATE, MIN_HEART_RATE, DATA_SOURCE,
       LENGTH(HEARTRATE) - LENGTH(REPLACE(HEARTRATE, ',', '')) + 1 AS hr_slots,
       substr(HEARTRATE, 1, 160) AS heartrate_prefix
FROM SPORT_ENTITY
ORDER BY START_TIME DESC
LIMIT 5;
"
