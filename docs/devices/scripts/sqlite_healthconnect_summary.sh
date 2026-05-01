#!/usr/bin/env bash
set -euo pipefail

DB_PATH="${1:-}"
HAYLOU_PACKAGE="${HAYLOU_PACKAGE:-com.yingsheng.hayloufun}"

if [[ -z "${DB_PATH}" ]]; then
  echo "Usage: $0 <healthcore.db>" >&2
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

DB_URI="file:${DB_PATH}?mode=ro&immutable=1"

run_sql() {
  sqlite3 -header -column "${DB_URI}" "$1"
}

echo "[database]"
echo "${DB_PATH}"
echo

echo "[tables]"
sqlite3 "${DB_URI}" '.tables'
echo

echo "[applications]"
run_sql "
SELECT id, package_name, COALESCE(app_name, '') AS app_name
FROM ApplicationInfo
ORDER BY package_name;
"
echo

echo "[interval_rows_by_source]"
run_sql "
SELECT
  COALESCE(ai.package_name, '<missing-app>') AS package_name,
  COALESCE(ai.app_name, '') AS app_name,
  i.data_type_id,
  COUNT(*) AS rows,
  datetime(MIN(i.start_time) / 1000, 'unixepoch') AS first_start_utc,
  datetime(MAX(i.end_time) / 1000, 'unixepoch') AS last_end_utc,
  datetime(MAX(i.update_time) / 1000, 'unixepoch') AS last_update_utc
FROM IntervalData i
LEFT JOIN ApplicationInfo ai ON ai.id = i.application_rid
GROUP BY ai.package_name, ai.app_name, i.data_type_id
ORDER BY rows DESC, package_name, i.data_type_id;
"
echo

echo "[series_rows_by_source]"
run_sql "
SELECT
  COALESCE(ai.package_name, '<missing-app>') AS package_name,
  COALESCE(ai.app_name, '') AS app_name,
  s.data_type_id,
  COUNT(*) AS rows,
  datetime(MIN(s.start_time) / 1000, 'unixepoch') AS first_start_utc,
  datetime(MAX(s.end_time) / 1000, 'unixepoch') AS last_end_utc,
  datetime(MAX(s.update_time) / 1000, 'unixepoch') AS last_update_utc
FROM SeriesData s
LEFT JOIN ApplicationInfo ai ON ai.id = s.application_rid
GROUP BY ai.package_name, ai.app_name, s.data_type_id
ORDER BY rows DESC, package_name, s.data_type_id;
"
echo

echo "[sample_rows_by_source]"
run_sql "
SELECT
  COALESCE(ai.package_name, '<missing-app>') AS package_name,
  COALESCE(ai.app_name, '') AS app_name,
  sd.data_type_id,
  COUNT(*) AS rows,
  datetime(MIN(sd.instant_time) / 1000, 'unixepoch') AS first_instant_utc,
  datetime(MAX(sd.instant_time) / 1000, 'unixepoch') AS last_instant_utc,
  datetime(MAX(sd.update_time) / 1000, 'unixepoch') AS last_update_utc
FROM SampleData sd
LEFT JOIN ApplicationInfo ai ON ai.id = sd.application_rid
GROUP BY ai.package_name, ai.app_name, sd.data_type_id
ORDER BY rows DESC, package_name, sd.data_type_id;
"
echo

echo "[haylou_counts]"
run_sql "
WITH haylou AS (
  SELECT id FROM ApplicationInfo WHERE package_name = '${HAYLOU_PACKAGE}' LIMIT 1
)
SELECT 'IntervalData' AS table_name, COUNT(*) AS rows
FROM IntervalData
WHERE application_rid = (SELECT id FROM haylou)
UNION ALL
SELECT 'SeriesData', COUNT(*)
FROM SeriesData
WHERE application_rid = (SELECT id FROM haylou)
UNION ALL
SELECT 'SampleData', COUNT(*)
FROM SampleData
WHERE application_rid = (SELECT id FROM haylou);
"
echo

echo "[haylou_recent_interval]"
run_sql "
SELECT
  i.row_id,
  i.data_type_id,
  datetime(i.start_time / 1000, 'unixepoch') AS start_utc,
  datetime(i.end_time / 1000, 'unixepoch') AS end_utc,
  datetime(i.update_time / 1000, 'unixepoch') AS update_utc,
  i.client_id,
  i.recording_method
FROM IntervalData i
JOIN ApplicationInfo ai ON ai.id = i.application_rid
WHERE ai.package_name = '${HAYLOU_PACKAGE}'
ORDER BY i.update_time DESC
LIMIT 10;
"
echo

echo "[haylou_recent_series]"
run_sql "
SELECT
  s.row_id,
  s.data_type_id,
  datetime(s.start_time / 1000, 'unixepoch') AS start_utc,
  datetime(s.end_time / 1000, 'unixepoch') AS end_utc,
  datetime(s.update_time / 1000, 'unixepoch') AS update_utc,
  s.client_id,
  s.recording_method
FROM SeriesData s
JOIN ApplicationInfo ai ON ai.id = s.application_rid
WHERE ai.package_name = '${HAYLOU_PACKAGE}'
ORDER BY s.update_time DESC
LIMIT 10;
"
echo

echo "[haylou_recent_sample]"
run_sql "
SELECT
  sd.row_id,
  sd.data_type_id,
  datetime(sd.instant_time / 1000, 'unixepoch') AS instant_utc,
  datetime(sd.update_time / 1000, 'unixepoch') AS update_utc,
  sd.client_id,
  sd.recording_method
FROM SampleData sd
JOIN ApplicationInfo ai ON ai.id = sd.application_rid
WHERE ai.package_name = '${HAYLOU_PACKAGE}'
ORDER BY sd.update_time DESC
LIMIT 10;
"
