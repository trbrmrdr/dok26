#!/usr/bin/env node
"use strict";

const fs = require("fs");
const path = require("path");

const scriptDir = __dirname;
const projectRoot = path.resolve(scriptDir, "../../..");
const runtimeNodeModules = path.join(projectRoot, "server/runtime/node_modules");
const { Pool } = require(path.join(runtimeNodeModules, "pg"));

const defaults = {
  DB_HOST: "144.31.198.70",
  DB_PORT: "5432",
  DB_NAME: "n8n_db",
  DB_USER: "n8n",
  DB_PASSWORD: "n8npass",
  DB_SSL: "false",
  DB_SCHEMA: "dok26"
};

function usage() {
  console.log(`Usage:
  db_devices_list.sh [options]
  db_device_counts.sh --device-id <id> [options]
  db_device_export.sh --device-id <id> [options]

Shared options:
  --env-file <path>           load DB_* values from env file. Default: server/runtime/.env
  --schema <name>             database schema. Default: dok26

List options:
  --limit <n>                 number of devices to show. Default: 50

Counts/export options:
  --device-id <id>            selected server device id. You can also pass id as first arg.
  --scope <scope>             single or owner. Default: single
  --from <timestamp>          optional lower time bound.
  --to <timestamp>            optional upper time bound.
  --last-days <n>             convenience lower bound: now/to minus n days.
  --all-app-versions          include every effective source app version in the selected time window. Default.
  --full                      alias for --all-app-versions.
  --app-version <value>       filter by effective source app version. Can be repeated or comma-separated.
  --package-name <value>      filter by effective source package name. Can be repeated or comma-separated.
  --latest-app-versions <n>   include only the latest n effective source app versions for the selected scope.

Export options:
  -o, --out <file>            output manifest JSON file. With --single-file, output one JSON file.
  --out-dir <dir>             output directory. Default: docs/devices/db/local
  --single-file               legacy mode: write one large JSON file instead of split export.
`);
}

function pushList(target, rawValue) {
  for (const item of String(rawValue || "").split(",")) {
    const value = item.trim();
    if (value) {
      target.push(value);
    }
  }
}

function parseArgs(argv) {
  const [command, ...rest] = argv;
  const args = {
    command,
    limit: 50,
    envFile: path.join(projectRoot, "server/runtime/.env"),
    schema: undefined,
    deviceId: "",
    scope: "single",
    from: null,
    to: null,
    lastDays: null,
    appVersions: [],
    packageNames: [],
    latestAppVersions: 0,
    allAppVersions: false,
    outDir: "",
    singleFile: false,
    out: ""
  };

  for (let index = 0; index < rest.length; index += 1) {
    const item = rest[index];
    const next = () => {
      index += 1;
      if (index >= rest.length) {
        throw new Error(`Missing value for ${item}`);
      }
      return rest[index];
    };
    switch (item) {
      case "--limit":
        args.limit = Number(next());
        break;
      case "--env-file":
        args.envFile = path.resolve(next());
        break;
      case "--schema":
        args.schema = next();
        break;
      case "--device-id":
        args.deviceId = next();
        break;
      case "--scope":
        args.scope = next();
        break;
      case "--from":
        args.from = next();
        break;
      case "--to":
        args.to = next();
        break;
      case "--last-days":
        args.lastDays = Number(next());
        break;
      case "--all-app-versions":
      case "--full":
        args.allAppVersions = true;
        break;
      case "--app-version":
        pushList(args.appVersions, next());
        break;
      case "--package-name":
        pushList(args.packageNames, next());
        break;
      case "--latest-app-versions":
        args.latestAppVersions = Number(next());
        break;
      case "-o":
      case "--out":
        args.out = path.resolve(next());
        break;
      case "--out-dir":
        args.outDir = path.resolve(next());
        break;
      case "--single-file":
        args.singleFile = true;
        break;
      case "-h":
      case "--help":
        usage();
        process.exit(0);
        break;
      default:
        if (!args.deviceId && !item.startsWith("-")) {
          args.deviceId = item;
        } else {
          throw new Error(`Unknown option: ${item}`);
        }
    }
  }
  args.appVersions = uniqueStrings(args.appVersions);
  args.packageNames = uniqueStrings(args.packageNames);
  if (args.allAppVersions) {
    args.latestAppVersions = 0;
    args.appVersions = [];
  }
  return args;
}

function loadEnvFile(filePath) {
  if (!filePath || !fs.existsSync(filePath)) {
    return {};
  }
  const result = {};
  const lines = fs.readFileSync(filePath, "utf8").split(/\r?\n/);
  for (const rawLine of lines) {
    const line = rawLine.trim();
    if (!line || line.startsWith("#")) {
      continue;
    }
    const match = line.match(/^([A-Za-z_][A-Za-z0-9_]*)=(.*)$/);
    if (!match) {
      continue;
    }
    let value = match[2].trim();
    if (
      (value.startsWith('"') && value.endsWith('"')) ||
      (value.startsWith("'") && value.endsWith("'"))
    ) {
      value = value.slice(1, -1);
    }
    result[match[1]] = value;
  }
  return result;
}

function envValue(envFileValues, key) {
  return process.env[key] ?? envFileValues[key] ?? defaults[key];
}

function normalizeSchema(schema) {
  const value = schema || defaults.DB_SCHEMA;
  if (!/^[A-Za-z_][A-Za-z0-9_]*$/.test(value)) {
    throw new Error(`Invalid schema name: ${value}`);
  }
  return value;
}

function normalizeScope(scope) {
  if (scope === "single" || scope === "owner") {
    return scope;
  }
  throw new Error(`Invalid scope: ${scope}. Use single or owner.`);
}

function createPool(args) {
  const envFileValues = loadEnvFile(args.envFile);
  const sslRaw = envValue(envFileValues, "DB_SSL");
  const ssl = sslRaw === "true" || sslRaw === "TRUE" || sslRaw === "1"
    ? { rejectUnauthorized: false }
    : false;
  return new Pool({
    host: envValue(envFileValues, "DB_HOST"),
    port: Number(envValue(envFileValues, "DB_PORT")),
    database: envValue(envFileValues, "DB_NAME"),
    user: envValue(envFileValues, "DB_USER"),
    password: envValue(envFileValues, "DB_PASSWORD"),
    ssl,
    max: 2,
    connectionTimeoutMillis: 5000
  });
}

function printTarget(args, envFileValues, schema) {
  const host = envValue(envFileValues, "DB_HOST");
  const port = envValue(envFileValues, "DB_PORT");
  const database = envValue(envFileValues, "DB_NAME");
  const user = envValue(envFileValues, "DB_USER");
  console.error(`DB ${user}@${host}:${port}/${database}, schema=${schema}`);
}

function table(rows) {
  if (!rows.length) {
    console.log("(no rows)");
    return;
  }
  console.table(rows);
}

function assertLimit(value, name = "--limit") {
  if (!Number.isInteger(value) || value < 1) {
    throw new Error(`${name} must be a positive integer.`);
  }
}

function normalizeDateValue(value) {
  if (!value) {
    return null;
  }
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) {
    throw new Error(`Invalid timestamp: ${value}`);
  }
  return parsed.toISOString();
}

function resolveTimeRange(args) {
  const to = normalizeDateValue(args.to);
  let from = normalizeDateValue(args.from);
  if (args.lastDays != null) {
    if (!Number.isFinite(args.lastDays) || args.lastDays <= 0) {
      throw new Error("--last-days must be a positive number.");
    }
    if (!from) {
      const anchor = to ? new Date(to) : new Date();
      from = new Date(anchor.getTime() - args.lastDays * 24 * 60 * 60 * 1000).toISOString();
    }
  }
  return { from, to };
}

function uniqueStrings(values) {
  return [...new Set(
    values
      .map((value) => String(value || "").trim())
      .filter(Boolean)
  )];
}

function textValue(value) {
  if (value == null) {
    return "";
  }
  return String(value).trim();
}

function objectValue(value) {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value
    : {};
}

function textField(raw, context, ...keys) {
  for (const key of keys) {
    const value = textValue(raw[key] ?? context[key]);
    if (value) {
      return value;
    }
  }
  return "";
}

function stableJson(value) {
  if (value == null || typeof value !== "object") {
    return JSON.stringify(value);
  }
  if (Array.isArray(value)) {
    return `[${value.map(stableJson).join(",")}]`;
  }
  const keys = Object.keys(value).sort();
  return `{${keys.map((key) => `${JSON.stringify(key)}:${stableJson(value[key])}`).join(",")}}`;
}

function increment(map, key, amount = 1) {
  map.set(key, (map.get(key) || 0) + amount);
}

function countRows(map) {
  return Array.from(map.entries())
    .sort((a, b) => b[1] - a[1] || String(a[0]).localeCompare(String(b[0])))
    .map(([key, count]) => ({ key, count }));
}

function topRows(map, limit = 12) {
  return countRows(map).slice(0, limit);
}

function sourceAppVersionExpression(alias = "item") {
  return `COALESCE(NULLIF(${alias}.source_app_version, ''), d.app_version)`;
}

function sourcePackageNameExpression(alias = "item") {
  return `COALESCE(NULLIF(${alias}.source_package_name, ''), d.package_name)`;
}

function sourceSelectedColumns(alias = "item") {
  return `${alias}.*,
    ${sourceAppVersionExpression(alias)} AS effective_source_app_version,
    ${sourcePackageNameExpression(alias)} AS effective_source_package_name,
    d.label AS source_device_label,
    d.status AS source_device_status,
    d.stable_device_key AS source_stable_device_key`;
}

function sourceFilterWhere(alias = "item", offset = 4) {
  const appVersion = sourceAppVersionExpression(alias);
  const packageName = sourcePackageNameExpression(alias);
  return `AND ($${offset}::text[] IS NULL OR ${appVersion} = ANY($${offset}::text[]))
    AND ($${offset + 1}::text[] IS NULL OR EXISTS (
      SELECT 1 FROM unnest($${offset + 1}::text[]) AS pattern(value)
      WHERE ${appVersion} ILIKE ('%' || pattern.value || '%')
    ))
    AND ($${offset + 2}::text[] IS NULL OR EXISTS (
      SELECT 1 FROM unnest($${offset + 2}::text[]) AS pattern(value)
      WHERE ${packageName} ILIKE ('%' || pattern.value || '%')
    ))`;
}

function sourceFilterParams(selection) {
  return [
    selection.exactAppVersions.length ? selection.exactAppVersions : null,
    selection.appVersionPatterns.length ? selection.appVersionPatterns : null,
    selection.packageNamePatterns.length ? selection.packageNamePatterns : null
  ];
}

function timeWhere(columnStart, columnEnd, offset) {
  return `($${offset}::timestamptz IS NULL OR ${columnEnd} >= $${offset}::timestamptz)
    AND ($${offset + 1}::timestamptz IS NULL OR ${columnStart} <= $${offset + 1}::timestamptz)`;
}

function isoOrNull(value) {
  if (!value) {
    return null;
  }
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
}

function safePathSegment(value) {
  return String(value || "none")
    .replace(/[^A-Za-z0-9_.+-]+/g, "_")
    .replace(/^_+|_+$/g, "")
    .slice(0, 80) || "none";
}

function datePathSegment(value, fallback) {
  if (!value) {
    return fallback;
  }
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) {
    return fallback;
  }
  return parsed.toISOString()
    .replace(/\.\d{3}Z$/, "Z")
    .replace(/[-:]/g, "")
    .replace("T", "t")
    .replace("Z", "z");
}

function humanBytes(bytes) {
  const units = ["B", "KB", "MB", "GB"];
  let value = Number(bytes) || 0;
  let unitIndex = 0;
  while (value >= 1024 && unitIndex < units.length - 1) {
    value /= 1024;
    unitIndex += 1;
  }
  const precision = unitIndex === 0 ? 0 : 1;
  return `${value.toFixed(precision)} ${units[unitIndex]}`;
}

function writeJson(filePath, value) {
  fs.mkdirSync(path.dirname(filePath), { recursive: true });
  fs.writeFileSync(filePath, `${JSON.stringify(value, null, 2)}\n`);
  return fs.statSync(filePath).size;
}

function writeDataPart(exportDir, key, fileName, rows) {
  const absolutePath = path.join(exportDir, fileName);
  const bytes = writeJson(absolutePath, rows);
  return {
    key,
    file: fileName,
    relativePath: fileName,
    absolutePath,
    records: Array.isArray(rows) ? rows.length : 1,
    bytes,
    humanSize: humanBytes(bytes)
  };
}

async function resolveScope(pool, schema, deviceId, scope) {
  if (!deviceId) {
    throw new Error("--device-id is required.");
  }
  const selectedResult = await pool.query(
    `SELECT * FROM ${schema}.devices WHERE id = $1`,
    [deviceId]
  );
  const selected = selectedResult.rows[0];
  if (!selected) {
    throw new Error(`Device not found in DB: ${deviceId}`);
  }
  if (scope === "single") {
    return {
      selected,
      deviceIds: [selected.id]
    };
  }
  const ownerResult = await pool.query(
    `SELECT id FROM ${schema}.devices WHERE owner_user_id = $1 ORDER BY id`,
    [selected.owner_user_id]
  );
  return {
    selected,
    deviceIds: ownerResult.rows.map((row) => row.id)
  };
}

async function querySourceOptions(pool, schema, deviceIds, from, to) {
  const result = await pool.query(
    `WITH source_options AS (
       SELECT
         d.app_version AS app_version,
         d.package_name AS package_name,
         COALESCE(d.last_seen_at, d.updated_at, d.created_at) AS observed_at,
         'devices'::text AS source_table
       FROM ${schema}.devices d
       WHERE d.id = ANY($1::text[])
       UNION ALL
       SELECT
         ${sourceAppVersionExpression()} AS app_version,
         ${sourcePackageNameExpression()} AS package_name,
         item.recorded_end_at AS observed_at,
         'location_chunks'::text AS source_table
       FROM ${schema}.location_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
       UNION ALL
       SELECT
         ${sourceAppVersionExpression()} AS app_version,
         ${sourcePackageNameExpression()} AS package_name,
         item.recorded_end_at AS observed_at,
         'health_chunks'::text AS source_table
       FROM ${schema}.health_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
       UNION ALL
       SELECT
         ${sourceAppVersionExpression()} AS app_version,
         ${sourcePackageNameExpression()} AS package_name,
         item.recorded_end_at AS observed_at,
         'runtime_log_chunks'::text AS source_table
       FROM ${schema}.runtime_log_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
       UNION ALL
       SELECT
         ${sourceAppVersionExpression()} AS app_version,
         ${sourcePackageNameExpression()} AS package_name,
         item.recorded_at AS observed_at,
         'device_snapshots'::text AS source_table
       FROM ${schema}.device_snapshots item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ($2::timestamptz IS NULL OR item.recorded_at >= $2::timestamptz)
         AND ($3::timestamptz IS NULL OR item.recorded_at <= $3::timestamptz)
     )
     SELECT
       app_version,
       package_name,
       COUNT(*)::int AS records,
       MIN(observed_at) AS first_at,
       MAX(observed_at) AS last_at,
       ARRAY_AGG(DISTINCT source_table ORDER BY source_table) AS source_tables
     FROM source_options
     WHERE COALESCE(NULLIF(app_version, ''), NULLIF(package_name, '')) IS NOT NULL
     GROUP BY app_version, package_name
     ORDER BY last_at DESC NULLS LAST, app_version, package_name`,
    [deviceIds, from, to]
  );
  return result.rows.map((row) => ({
    ...row,
    first_at: isoOrNull(row.first_at),
    last_at: isoOrNull(row.last_at)
  }));
}

async function resolveSourceSelection(pool, schema, deviceIds, args, from, to) {
  if (args.latestAppVersions !== 0) {
    assertLimit(args.latestAppVersions, "--latest-app-versions");
  }
  const sourceOptions = await querySourceOptions(pool, schema, deviceIds, from, to);
  const exactAppVersions = [];
  if (args.latestAppVersions > 0) {
    for (const row of sourceOptions) {
      const version = String(row.app_version || "").trim();
      if (version && !exactAppVersions.includes(version)) {
        exactAppVersions.push(version);
      }
      if (exactAppVersions.length >= args.latestAppVersions) {
        break;
      }
    }
  }
  return {
    sourceOptions,
    exactAppVersions,
    appVersionPatterns: uniqueStrings(args.appVersions),
    packageNamePatterns: uniqueStrings(args.packageNames)
  };
}

function printSelection(scope, selected, deviceIds, from, to, selection) {
  console.error(`selected=${selected.id}, scope=${scope}, devices=${deviceIds.join(",")}`);
  console.error(`time=${from || "*"}..${to || "*"}`);
  if (selection.exactAppVersions.length) {
    console.error(`latest/effective app versions=${selection.exactAppVersions.join(",")}`);
    console.error("note=version-filtered result; use --all-app-versions for a full time-window export.");
  } else if (!selection.appVersionPatterns.length) {
    console.error("app version selection=all effective versions");
  }
  if (selection.appVersionPatterns.length) {
    console.error(`app version filter=${selection.appVersionPatterns.join(",")}`);
  }
  if (selection.packageNamePatterns.length) {
    console.error(`package filter=${selection.packageNamePatterns.join(",")}`);
  }
}

async function listDevices(pool, schema, limit) {
  assertLimit(limit);
  const result = await pool.query(
    `SELECT
       d.id AS device_id,
       d.owner_user_id AS owner_id,
       COALESCE(u.display_name, u.phone, u.external_user_key, '') AS owner,
       d.device_kind,
       d.platform,
       COALESCE(NULLIF(d.label, ''), concat_ws(' ', NULLIF(d.vendor, ''), NULLIF(d.model, ''))) AS label,
       d.app_version,
       d.package_name,
       COALESCE(av.app_versions, ARRAY[]::text[]) AS source_app_versions,
       COALESCE(av.package_names, ARRAY[]::text[]) AS source_package_names,
       d.status,
       d.last_seen_at,
       d.last_location_at,
       d.last_health_at,
       d.last_log_at,
       COALESCE(lc.count, 0)::int AS gps_chunks,
       COALESCE(hc.count, 0)::int AS health_chunks,
       COALESCE(rlc.count, 0)::int AS runtime_chunks,
       COALESCE(ds.count, 0)::int AS snapshots
     FROM ${schema}.devices d
     LEFT JOIN ${schema}.users u ON u.id = d.owner_user_id
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count FROM ${schema}.location_chunks item WHERE item.device_id = d.id
     ) lc ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count FROM ${schema}.health_chunks item WHERE item.device_id = d.id
     ) hc ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count FROM ${schema}.runtime_log_chunks item WHERE item.device_id = d.id
     ) rlc ON TRUE
     LEFT JOIN LATERAL (
       SELECT COUNT(*)::int AS count FROM ${schema}.device_snapshots item WHERE item.device_id = d.id
     ) ds ON TRUE
     LEFT JOIN LATERAL (
       SELECT
         ARRAY_AGG(DISTINCT app_version) FILTER (WHERE app_version IS NOT NULL AND app_version <> '') AS app_versions,
         ARRAY_AGG(DISTINCT package_name) FILTER (WHERE package_name IS NOT NULL AND package_name <> '') AS package_names
       FROM (
         SELECT d.app_version AS app_version, d.package_name AS package_name
         UNION ALL
         SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
         FROM ${schema}.location_chunks item
         WHERE item.device_id = d.id
         UNION ALL
         SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
         FROM ${schema}.health_chunks item
         WHERE item.device_id = d.id
         UNION ALL
         SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
         FROM ${schema}.runtime_log_chunks item
         WHERE item.device_id = d.id
         UNION ALL
         SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
         FROM ${schema}.device_snapshots item
         WHERE item.device_id = d.id
       ) source_options
     ) av ON TRUE
     ORDER BY COALESCE(d.last_seen_at, d.updated_at, d.created_at) DESC
     LIMIT $1`,
    [limit]
  );
  table(result.rows);
}

async function counts(pool, schema, args) {
  const scope = normalizeScope(args.scope);
  const { selected, deviceIds } = await resolveScope(pool, schema, args.deviceId, scope);
  const { from, to } = resolveTimeRange(args);
  const selection = await resolveSourceSelection(pool, schema, deviceIds, args, from, to);
  const filterParams = sourceFilterParams(selection);
  printSelection(scope, selected, deviceIds, from, to, selection);

  console.log("\nsource app/package options");
  table(selection.sourceOptions);

  const main = await pool.query(
    `WITH
     location_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.location_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     ),
     health_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.health_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     ),
     runtime_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.runtime_log_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     ),
     snapshot_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.device_snapshots item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ($2::timestamptz IS NULL OR item.recorded_at >= $2::timestamptz)
         AND ($3::timestamptz IS NULL OR item.recorded_at <= $3::timestamptz)
         ${sourceFilterWhere()}
     ),
     health_samples AS (
       SELECT source_adapter_id, effective_source_app_version, effective_source_package_name, recorded_end_at, sample
       FROM health_filtered
       CROSS JOIN LATERAL jsonb_array_elements(samples) AS sample
     ),
     runtime_events AS (
       SELECT
         device_id,
         max_level,
         effective_source_app_version,
         effective_source_package_name,
         recorded_end_at,
         event,
         COALESCE(
           NULLIF(event->>'eventId', ''),
           NULLIF(event->>'event_id', ''),
           NULLIF(event->'context'->>'eventId', ''),
           NULLIF(event->'context'->>'event_id', '')
         ) AS event_id
       FROM runtime_filtered
       CROSS JOIN LATERAL jsonb_array_elements(events) AS event
     )
     SELECT 'scope' AS section, 'devices' AS key, $7::text AS value, NULL::text AS first_at, NULL::text AS last_at
     UNION ALL
     SELECT 'chunks', 'location_chunks', COUNT(*)::text, MIN(recorded_start_at)::text, MAX(recorded_end_at)::text FROM location_filtered
     UNION ALL
     SELECT 'chunks', 'health_chunks', COUNT(*)::text, MIN(recorded_start_at)::text, MAX(recorded_end_at)::text FROM health_filtered
     UNION ALL
     SELECT 'chunks', 'runtime_log_chunks', COUNT(*)::text, MIN(recorded_start_at)::text, MAX(recorded_end_at)::text FROM runtime_filtered
     UNION ALL
     SELECT 'chunks', 'device_snapshots', COUNT(*)::text, MIN(recorded_at)::text, MAX(recorded_at)::text FROM snapshot_filtered
     UNION ALL
     SELECT 'expanded', 'gps_points', COALESCE(SUM(point_count), 0)::text, MIN(recorded_start_at)::text, MAX(recorded_end_at)::text FROM location_filtered
     UNION ALL
     SELECT 'expanded', 'health_samples', COUNT(*)::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM health_samples
     UNION ALL
     SELECT 'expanded', 'health_hr_samples', COUNT(*) FILTER (
       WHERE COALESCE(sample->>'hr', sample->>'heartRate', sample->>'heartRateBpm', sample->>'pulse', sample->>'pulseBpm') IS NOT NULL
     )::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM health_samples
     UNION ALL
     SELECT 'expanded', 'health_steps_samples', COUNT(*) FILTER (
       WHERE COALESCE(sample->>'steps', sample->>'stepCount') IS NOT NULL
     )::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM health_samples
     UNION ALL
     SELECT 'expanded', 'runtime_events', COUNT(*)::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM runtime_events
     UNION ALL
     SELECT 'expanded', 'runtime_events_unique', COUNT(DISTINCT COALESCE(
       'event:' || device_id || ':' || event_id,
       'fallback:' || device_id || ':' ||
         COALESCE(event->>'t', '') || '|' ||
         COALESCE(event->>'level', max_level, 'info') || '|' ||
         COALESCE(event->>'scope', 'runtime') || '|' ||
         COALESCE(event->>'message', '') || '|' ||
         COALESCE((event->'context')::text, '{}')
     ))::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM runtime_events
     UNION ALL
     SELECT 'expanded', 'runtime_events_with_event_id', COUNT(*) FILTER (
       WHERE event_id IS NOT NULL
     )::text, MIN(recorded_end_at)::text, MAX(recorded_end_at)::text FROM runtime_events
     ORDER BY section, key`,
    [deviceIds, from, to, ...filterParams, String(deviceIds.length)]
  );
  table(main.rows);

  const healthSources = await pool.query(
    `WITH health_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.health_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     )
     SELECT
       source_adapter_id,
       effective_source_app_version AS app_version,
       effective_source_package_name AS package_name,
       COUNT(*)::int AS chunks,
       COALESCE(SUM(sample_count), 0)::int AS samples,
       MIN(recorded_start_at) AS first_at,
       MAX(recorded_end_at) AS last_at
     FROM health_filtered
     GROUP BY source_adapter_id, effective_source_app_version, effective_source_package_name
     ORDER BY last_at DESC NULLS LAST, chunks DESC`,
    [deviceIds, from, to, ...filterParams]
  );
  console.log("\nhealth by source_adapter_id/app_version");
  table(healthSources.rows);

  const gpsSources = await pool.query(
    `WITH location_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.location_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     )
     SELECT
       source_adapter_id,
       effective_source_app_version AS app_version,
       effective_source_package_name AS package_name,
       COUNT(*)::int AS chunks,
       COALESCE(SUM(point_count), 0)::int AS points,
       MIN(recorded_start_at) AS first_at,
       MAX(recorded_end_at) AS last_at
     FROM location_filtered
     GROUP BY source_adapter_id, effective_source_app_version, effective_source_package_name
     ORDER BY last_at DESC NULLS LAST, chunks DESC`,
    [deviceIds, from, to, ...filterParams]
  );
  console.log("\ngps by source_adapter_id/app_version");
  table(gpsSources.rows);

  const runtimeLevels = await pool.query(
    `WITH runtime_filtered AS (
       SELECT ${sourceSelectedColumns()}
       FROM ${schema}.runtime_log_chunks item
       JOIN ${schema}.devices d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
         AND ${timeWhere("item.recorded_start_at", "item.recorded_end_at", 2)}
         ${sourceFilterWhere()}
     )
     SELECT
       max_level,
       effective_source_app_version AS app_version,
       effective_source_package_name AS package_name,
       COUNT(*)::int AS chunks,
       COALESCE(SUM(event_count), 0)::int AS events,
       MIN(recorded_start_at) AS first_at,
       MAX(recorded_end_at) AS last_at
     FROM runtime_filtered
     GROUP BY max_level, effective_source_app_version, effective_source_package_name
     ORDER BY last_at DESC NULLS LAST, chunks DESC`,
    [deviceIds, from, to, ...filterParams]
  );
  console.log("\nruntime by max_level/app_version");
  table(runtimeLevels.rows);
}

async function selectRows(pool, schema, tableName, deviceIds, from, to, startColumn, endColumn, selection) {
  const result = await pool.query(
    `SELECT ${sourceSelectedColumns()}
     FROM ${schema}.${tableName} item
     JOIN ${schema}.devices d ON d.id = item.device_id
     WHERE item.device_id = ANY($1::text[])
       AND ${timeWhere(`item.${startColumn}`, `item.${endColumn}`, 2)}
       ${sourceFilterWhere()}
     ORDER BY item.${endColumn}, item.id`,
    [deviceIds, from, to, ...sourceFilterParams(selection)]
  );
  return result.rows;
}

async function selectSnapshots(pool, schema, deviceIds, from, to, selection) {
  const result = await pool.query(
    `SELECT ${sourceSelectedColumns()}
     FROM ${schema}.device_snapshots item
     JOIN ${schema}.devices d ON d.id = item.device_id
     WHERE item.device_id = ANY($1::text[])
       AND ($2::timestamptz IS NULL OR item.recorded_at >= $2::timestamptz)
       AND ($3::timestamptz IS NULL OR item.recorded_at <= $3::timestamptz)
       ${sourceFilterWhere()}
     ORDER BY item.recorded_at, item.id`,
    [deviceIds, from, to, ...sourceFilterParams(selection)]
  );
  return result.rows;
}

function expandGpsPoints(chunks) {
  return chunks.flatMap((chunk) =>
    (Array.isArray(chunk.points) ? chunk.points : []).map((point, index) => ({
      chunk_id: chunk.id,
      device_id: chunk.device_id,
      source_adapter_id: chunk.source_adapter_id,
      source_app_version: chunk.source_app_version,
      source_package_name: chunk.source_package_name,
      effective_source_app_version: chunk.effective_source_app_version,
      effective_source_package_name: chunk.effective_source_package_name,
      recorded_start_at: chunk.recorded_start_at,
      recorded_end_at: chunk.recorded_end_at,
      received_at: chunk.received_at,
      point_index: index + 1,
      point
    }))
  );
}

function expandHealthSamples(chunks) {
  return chunks.flatMap((chunk) =>
    (Array.isArray(chunk.samples) ? chunk.samples : []).map((sample, index) => ({
      chunk_id: chunk.id,
      device_id: chunk.device_id,
      source_adapter_id: chunk.source_adapter_id,
      source_app_version: chunk.source_app_version,
      source_package_name: chunk.source_package_name,
      effective_source_app_version: chunk.effective_source_app_version,
      effective_source_package_name: chunk.effective_source_package_name,
      recorded_start_at: chunk.recorded_start_at,
      recorded_end_at: chunk.recorded_end_at,
      received_at: chunk.received_at,
      sample_index: index + 1,
      sample
    }))
  );
}

function expandRuntimeEvents(chunks) {
  return chunks.flatMap((chunk) =>
    (Array.isArray(chunk.events) ? chunk.events : []).map((event, index) => {
      const context = objectValue(event && event.context);
      const eventId = textField(event || {}, context, "eventId", "event_id");
      const localRecordId =
        textField(event || {}, context, "localRecordId", "local_record_id", "recordId", "record_id") ||
        eventId;
      return {
        chunk_id: chunk.id,
        device_id: chunk.device_id,
        source_app_version: chunk.source_app_version,
        source_package_name: chunk.source_package_name,
        effective_source_app_version: chunk.effective_source_app_version,
        effective_source_package_name: chunk.effective_source_package_name,
        recorded_start_at: chunk.recorded_start_at,
        recorded_end_at: chunk.recorded_end_at,
        received_at: chunk.received_at,
        max_level: chunk.max_level,
        scopes: chunk.scopes,
        event_index: index + 1,
        event_id: eventId || null,
        local_record_id: localRecordId || null,
        event
      };
    })
  );
}

function hasHr(sample) {
  return sample.hr != null ||
    sample.heartRate != null ||
    sample.heartRateBpm != null ||
    sample.pulse != null ||
    sample.pulseBpm != null;
}

function hasSteps(sample) {
  return sample.steps != null || sample.stepCount != null;
}

function eventLevel(row) {
  const event = objectValue(row.event);
  return textValue(event.level || row.max_level || "info").toLowerCase() || "info";
}

function eventScope(row) {
  const event = objectValue(row.event);
  return textValue(event.scope || "runtime").toLowerCase() || "runtime";
}

function eventMessage(row) {
  const event = objectValue(row.event);
  return textValue(event.message || "");
}

function eventTime(row) {
  const event = objectValue(row.event);
  return textValue(event.t || row.recorded_end_at || row.recorded_start_at);
}

function runtimeEventDedupKey(row) {
  const event = objectValue(row.event);
  const context = objectValue(event.context);
  const eventId = textValue(row.event_id) ||
    textField(event, context, "eventId", "event_id");
  if (eventId) {
    return `event:${row.device_id || "unknown"}:${eventId}`;
  }
  return `fallback:${row.device_id || "unknown"}:${stableJson({
    t: eventTime(row),
    level: eventLevel(row),
    scope: eventScope(row),
    message: eventMessage(row),
    context
  })}`;
}

function isoRange(rows, value) {
  let first = null;
  let last = null;
  for (const row of rows) {
    const text = textValue(value(row));
    if (!text) {
      continue;
    }
    const parsed = isoOrNull(text);
    if (!parsed) {
      continue;
    }
    first = first && first < parsed ? first : parsed;
    last = last && last > parsed ? last : parsed;
  }
  return { first, last };
}

function buildRuntimeAnalysis(runtimeEvents) {
  const rawByLevel = new Map();
  const uniqueByLevel = new Map();
  const uniqueByAppVersion = new Map();
  const uniqueErrors = new Map();
  const uniqueWarnings = new Map();
  const unique = new Map();
  let rowsWithEventId = 0;

  for (const row of runtimeEvents) {
    const level = eventLevel(row);
    increment(rawByLevel, level);
    if (textValue(row.event_id)) {
      rowsWithEventId += 1;
    }
    const key = runtimeEventDedupKey(row);
    if (!unique.has(key)) {
      unique.set(key, row);
    }
  }

  for (const row of unique.values()) {
    const level = eventLevel(row);
    const scope = eventScope(row);
    const message = eventMessage(row);
    increment(uniqueByLevel, level);
    increment(uniqueByAppVersion, row.effective_source_app_version || "unknown");
    if (level === "error" || level === "fatal") {
      increment(uniqueErrors, `${scope} | ${message}`);
    } else if (level === "warn") {
      increment(uniqueWarnings, `${scope} | ${message}`);
    }
  }

  return {
    rawEvents: runtimeEvents.length,
    uniqueEvents: unique.size,
    duplicateEvents: Math.max(0, runtimeEvents.length - unique.size),
    rowsWithEventId,
    eventIdCoveragePct: runtimeEvents.length
      ? Number(((rowsWithEventId / runtimeEvents.length) * 100).toFixed(1))
      : 0,
    rawByLevel: countRows(rawByLevel),
    uniqueByLevel: countRows(uniqueByLevel),
    uniqueByAppVersion: countRows(uniqueByAppVersion),
    topUniqueErrors: topRows(uniqueErrors, 12),
    topUniqueWarnings: topRows(uniqueWarnings, 12)
  };
}

function buildAnalysisSummary({
  counts,
  sourceSummary,
  gpsPoints,
  healthSamples,
  runtimeEvents,
  deviceSnapshots
}) {
  return {
    schemaVersion: 1,
    kind: "watch_guard_export_analysis_summary",
    counts,
    freshness: {
      gps: isoRange(gpsPoints, (row) => objectValue(row.point).t || row.recorded_end_at),
      health: isoRange(healthSamples, (row) => objectValue(row.sample).t || row.recorded_end_at),
      runtime: isoRange(runtimeEvents, eventTime),
      snapshots: isoRange(deviceSnapshots, (row) => row.recorded_at)
    },
    health: {
      samples: healthSamples.length,
      hrSamples: healthSamples.filter((row) => hasHr(row.sample || {})).length,
      stepsSamples: healthSamples.filter((row) => hasSteps(row.sample || {})).length,
      byAppVersion: sourceSummary.healthByAppVersion,
      bySourceAdapter: sourceSummary.healthBySourceAdapter
    },
    gps: {
      points: gpsPoints.length,
      byAppVersion: sourceSummary.gpsByAppVersion,
      bySourceAdapter: sourceSummary.gpsBySourceAdapter
    },
    runtime: buildRuntimeAnalysis(runtimeEvents),
    snapshots: {
      rows: deviceSnapshots.length,
      byAppVersion: sourceSummary.snapshotByAppVersion
    }
  };
}

function groupBy(rows, key, sampleField) {
  const map = new Map();
  for (const row of rows) {
    const value = row[key] || "unknown";
    const current = map.get(value) || {
      [key]: value,
      chunks: 0,
      samples: 0,
      points: 0,
      events: 0,
      first_at: null,
      last_at: null
    };
    current.chunks += 1;
    if (sampleField && Number.isFinite(Number(row[sampleField]))) {
      current.samples += Number(row[sampleField]);
      current.points += Number(row[sampleField]);
      current.events += Number(row[sampleField]);
    }
    const first = row.recorded_start_at || row.recorded_at;
    const last = row.recorded_end_at || row.recorded_at;
    current.first_at = current.first_at && first
      ? new Date(Math.min(new Date(current.first_at).getTime(), new Date(first).getTime())).toISOString()
      : first || current.first_at;
    current.last_at = current.last_at && last
      ? new Date(Math.max(new Date(current.last_at).getTime(), new Date(last).getTime())).toISOString()
      : last || current.last_at;
    map.set(value, current);
  }
  return Array.from(map.values());
}

async function exportDevice(pool, schema, args) {
  const scope = normalizeScope(args.scope);
  const { selected, deviceIds } = await resolveScope(pool, schema, args.deviceId, scope);
  const { from, to } = resolveTimeRange(args);
  const selection = await resolveSourceSelection(pool, schema, deviceIds, args, from, to);
  printSelection(scope, selected, deviceIds, from, to, selection);

  const safeDeviceId = safePathSegment(selected.id);
  const exportedAt = new Date().toISOString();
  const stamp = exportedAt.replace(/[-:]/g, "").replace(/\..+$/, "").replace("T", "_");
  const effectiveTo = to || exportedAt;
  const rangeLabel = `from_${datePathSegment(from, "beginning")}_to_${datePathSegment(effectiveTo, "open")}`;
  const versionLabel = selection.exactAppVersions.length
    ? `latest${selection.exactAppVersions.length}_app_versions`
    : (selection.appVersionPatterns.length ? `app_${safePathSegment(selection.appVersionPatterns.join("_"))}` : "all_app_versions");
  const outputRoot = args.outDir || path.join(projectRoot, "docs/devices/db/local");
  const exportName = `${rangeLabel}_${scope}_${versionLabel}_${stamp}`;
  const deviceDir = path.join(outputRoot, safeDeviceId);
  const exportDir = args.out && !args.singleFile
    ? path.dirname(args.out)
    : path.join(deviceDir, exportName);
  const manifestPath = args.out && !args.singleFile
    ? args.out
    : path.join(exportDir, "manifest.json");
  const singleFilePath = args.out || path.join(deviceDir, `${exportName}.json`);

  const devices = (await pool.query(
    `SELECT d.*, to_jsonb(u) AS owner
     FROM ${schema}.devices d
     LEFT JOIN ${schema}.users u ON u.id = d.owner_user_id
     WHERE d.id = ANY($1::text[])
     ORDER BY d.id`,
    [deviceIds]
  )).rows;
  const locationChunks = await selectRows(pool, schema, "location_chunks", deviceIds, from, to, "recorded_start_at", "recorded_end_at", selection);
  const healthChunks = await selectRows(pool, schema, "health_chunks", deviceIds, from, to, "recorded_start_at", "recorded_end_at", selection);
  const runtimeLogChunks = await selectRows(pool, schema, "runtime_log_chunks", deviceIds, from, to, "recorded_start_at", "recorded_end_at", selection);
  const deviceSnapshots = await selectSnapshots(pool, schema, deviceIds, from, to, selection);

  const gpsPoints = expandGpsPoints(locationChunks);
  const healthSamples = expandHealthSamples(healthChunks);
  const runtimeEvents = expandRuntimeEvents(runtimeLogChunks);

  const exportMeta = {
    exportedAt,
    selectedDeviceId: selected.id,
    scope,
    deviceIds,
    from,
    to,
    effectiveExportWindow: {
      from,
      to: effectiveTo,
      toWasOpenEnded: !to
    },
    schema,
    appVersionFilter: {
      latestAppVersions: args.latestAppVersions,
      exactAppVersions: selection.exactAppVersions,
      appVersionPatterns: selection.appVersionPatterns,
      packageNamePatterns: selection.packageNamePatterns
    },
    purpose: "Watch Guard server device research export for GPS/health/runtime/snapshot analysis"
  };
  const countsPayload = {
    devices: devices.length,
    locationChunks: locationChunks.length,
    locationPointsDeclared: locationChunks.reduce((sum, row) => sum + Number(row.point_count || 0), 0),
    locationPointsExpanded: gpsPoints.length,
    healthChunks: healthChunks.length,
    healthSamplesDeclared: healthChunks.reduce((sum, row) => sum + Number(row.sample_count || 0), 0),
    healthSamplesExpanded: healthSamples.length,
    healthHrSamples: healthSamples.filter((row) => hasHr(row.sample || {})).length,
    healthStepsSamples: healthSamples.filter((row) => hasSteps(row.sample || {})).length,
    runtimeLogChunks: runtimeLogChunks.length,
    runtimeEventsDeclared: runtimeLogChunks.reduce((sum, row) => sum + Number(row.event_count || 0), 0),
    runtimeEventsExpanded: runtimeEvents.length,
    deviceSnapshots: deviceSnapshots.length
  };
  const sourceSummary = {
    sourceOptions: selection.sourceOptions,
    healthBySourceAdapter: groupBy(healthChunks, "source_adapter_id", "sample_count"),
    healthByAppVersion: groupBy(healthChunks, "effective_source_app_version", "sample_count"),
    healthByPackageName: groupBy(healthChunks, "effective_source_package_name", "sample_count"),
    gpsBySourceAdapter: groupBy(locationChunks, "source_adapter_id", "point_count"),
    gpsByAppVersion: groupBy(locationChunks, "effective_source_app_version", "point_count"),
    gpsByPackageName: groupBy(locationChunks, "effective_source_package_name", "point_count"),
    runtimeByMaxLevel: groupBy(runtimeLogChunks, "max_level", "event_count"),
    runtimeByAppVersion: groupBy(runtimeLogChunks, "effective_source_app_version", "event_count"),
    snapshotByAppVersion: groupBy(deviceSnapshots, "effective_source_app_version")
  };
  const analysisSummary = buildAnalysisSummary({
    counts: countsPayload,
    sourceSummary,
    gpsPoints,
    healthSamples,
    runtimeEvents,
    deviceSnapshots
  });

  if (args.singleFile) {
    const payload = {
      exportMeta,
      counts: countsPayload,
      sourceSummary,
      analysisSummary,
      devices,
      locationChunks,
      gpsPoints,
      healthChunks,
      healthSamples,
      runtimeLogChunks,
      runtimeEvents,
      deviceSnapshots
    };

    const bytes = writeJson(singleFilePath, payload);
    console.error(`Done. Single-file output: ${singleFilePath} (${humanBytes(bytes)})`);
    return;
  }

  const files = [
    writeDataPart(exportDir, "analysisSummary", "analysis_summary.json", analysisSummary),
    writeDataPart(exportDir, "devices", "devices.json", devices),
    writeDataPart(exportDir, "locationChunks", "location_chunks.json", locationChunks),
    writeDataPart(exportDir, "gpsPoints", "gps_points.json", gpsPoints),
    writeDataPart(exportDir, "healthChunks", "health_chunks.json", healthChunks),
    writeDataPart(exportDir, "healthSamples", "health_samples.json", healthSamples),
    writeDataPart(exportDir, "runtimeLogChunks", "runtime_log_chunks.json", runtimeLogChunks),
    writeDataPart(exportDir, "runtimeEvents", "runtime_events.json", runtimeEvents),
    writeDataPart(exportDir, "deviceSnapshots", "device_snapshots.json", deviceSnapshots)
  ];
  const totalDataBytes = files.reduce((sum, file) => sum + file.bytes, 0);
  const manifest = {
    schemaVersion: 1,
    kind: "watch_guard_db_split_export",
    exportMeta,
    folder: {
      outputRoot,
      deviceDir,
      exportDir,
      manifestPath
    },
    counts: countsPayload,
    sourceSummary,
    analysisSummary,
    files,
    storage: {
      totalDataBytes,
      totalDataHumanSize: humanBytes(totalDataBytes)
    },
    recommendedReadOrder: [
      "manifest.json",
      "analysis_summary.json",
      "runtime_events.json",
      "runtime_log_chunks.json",
      "health_samples.json",
      "health_chunks.json",
      "gps_points.json",
      "location_chunks.json",
      "device_snapshots.json",
      "devices.json"
    ]
  };

  const manifestBytes = writeJson(manifestPath, manifest);
  console.error(`Done. Manifest: ${manifestPath} (${humanBytes(manifestBytes)})`);
  console.error(`Data files: ${exportDir} (${humanBytes(totalDataBytes)})`);
  for (const file of files) {
    console.error(`- ${file.file}: ${file.records} records, ${file.humanSize}`);
  }
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (!args.command || !["list", "counts", "export"].includes(args.command)) {
    usage();
    process.exit(args.command ? 2 : 0);
  }
  const envFileValues = loadEnvFile(args.envFile);
  const schema = normalizeSchema(args.schema || envFileValues.DB_SCHEMA || process.env.DB_SCHEMA || defaults.DB_SCHEMA);
  printTarget(args, envFileValues, schema);
  const pool = createPool({ ...args, schema });
  try {
    if (args.command === "list") {
      await listDevices(pool, schema, args.limit);
    } else if (args.command === "counts") {
      await counts(pool, schema, args);
    } else {
      await exportDevice(pool, schema, args);
    }
  } finally {
    await pool.end();
  }
}

main().catch((error) => {
  console.error(error.message || error);
  process.exit(1);
});
