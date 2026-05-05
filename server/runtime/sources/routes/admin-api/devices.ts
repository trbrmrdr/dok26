import { Request, Response, Router } from "express";
import db from "../../database/connection";
import SchemaUtils, { ColumnMetadata } from "../../database/schemaUtils";
import {
  getDeviceRuntimePolicy,
  resolveAdminDeviceScope,
  updateDeviceRuntimePolicy
} from "../../services/devices.service";
import { buildAdminWhereClause, parseAdminFilters } from "../../utils/filters";
import { getContentRange, parsePagination } from "../../utils/pagination";

const router = Router();
const SCHEMA = SchemaUtils.getSchemaName();

type ChunkTable = "location_chunks" | "health_chunks" | "runtime_log_chunks" | "device_snapshots";
type AdminRecord = Record<string, any>;

const DEFAULT_SORT_BY_TABLE: Record<ChunkTable | "device_diagnostics_latest", string> = {
  device_diagnostics_latest: "last_seen_at",
  location_chunks: "recorded_end_at",
  health_chunks: "recorded_end_at",
  runtime_log_chunks: "recorded_end_at",
  device_snapshots: "recorded_at"
};

const quoteTable = (table: string): string => {
  return `${SchemaUtils.quoteIdent(SCHEMA)}.${SchemaUtils.quoteIdent(table)}`;
};

const getColumns = async (table: string): Promise<ColumnMetadata[]> => {
  return SchemaUtils.getAllowedColumns(db.query.bind(db), SCHEMA, table);
};

const listRows = async (
  req: Request,
  res: Response,
  table: ChunkTable | "device_diagnostics_latest",
  forcedFilters: Record<string, unknown> = {}
): Promise<void> => {
  const columns = await getColumns(table);
  const columnMap = new Map(columns.map((column) => [column.name, column]));
  const defaultSort = DEFAULT_SORT_BY_TABLE[table];
  const pagination = parsePagination(req.query as Record<string, unknown>, {
    defaultSort,
    defaultOrder: "DESC"
  });
  const sortColumn = columnMap.has(pagination.sort) ? pagination.sort : defaultSort;
  const where = buildAdminWhereClause(
    parseAdminFilters(req.query as Record<string, unknown>),
    columns,
    forcedFilters
  );
  const rows = await db.query(
    `SELECT * FROM ${quoteTable(table)}
     ${where.sql}
     ORDER BY ${SchemaUtils.quoteIdent(sortColumn)} ${pagination.order}
     LIMIT $${where.values.length + 1} OFFSET $${where.values.length + 2}`,
    [...where.values, pagination.perPage, pagination.offset]
  );
  const countRows = await db.query<{ count: number }>(
    `SELECT COUNT(*)::int AS count FROM ${quoteTable(table)} ${where.sql}`,
    where.values
  );
  const total = Number(countRows[0]?.count || 0);

  res.set("X-Total-Count", String(total));
  res.set("Content-Range", getContentRange(table, total, pagination));
  res.json(rows);
};

const getRecentRows = async (table: ChunkTable, deviceId: string, sortColumn: string) => {
  return db.query(
    `SELECT * FROM ${quoteTable(table)}
     WHERE device_id = $1
     ORDER BY ${SchemaUtils.quoteIdent(sortColumn)} DESC
     LIMIT 10`,
    [deviceId]
  );
};

const firstValue = (value: unknown): string | undefined => {
  if (Array.isArray(value)) {
    return firstValue(value[0]);
  }
  if (value == null) {
    return undefined;
  }
  return String(value);
};

const parseLimit = (value: unknown, fallback: number, max: number): number => {
  const parsed = Number.parseInt(firstValue(value) || "", 10);
  if (!Number.isFinite(parsed) || parsed < 1) {
    return fallback;
  }
  return Math.min(parsed, max);
};

const parseDateValue = (value: unknown): Date | null => {
  const raw = firstValue(value);
  if (!raw) {
    return null;
  }
  const parsed = new Date(raw);
  return Number.isNaN(parsed.getTime()) ? null : parsed;
};

const sourceAppVersionExpression = (alias = "item"): string =>
  `COALESCE(NULLIF(${alias}.source_app_version, ''), d.app_version)`;

const sourcePackageNameExpression = (alias = "item"): string =>
  `COALESCE(NULLIF(${alias}.source_package_name, ''), d.package_name)`;

const hasTimeRange = (query: Record<string, unknown>): boolean => {
  return Boolean(parseDateValue(query.from) || parseDateValue(query.to));
};

const addDeviceInfoFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>
): void => {
  const appVersion = firstValue(query.appVersion ?? query.app_version);
  const packageName = firstValue(query.packageName ?? query.package_name);
  const status = firstValue(query.status);
  const sourceDeviceId = firstValue(
    query.sourceDeviceId ?? query.source_device_id
  );

  if (sourceDeviceId) {
    values.push(sourceDeviceId);
    where.push(`item.device_id = $${values.length}`);
  }
  if (appVersion) {
    values.push(`%${appVersion}%`);
    where.push(`${sourceAppVersionExpression()} ILIKE $${values.length}`);
  }
  if (packageName) {
    values.push(`%${packageName}%`);
    where.push(`${sourcePackageNameExpression()} ILIKE $${values.length}`);
  }
  if (status) {
    values.push(status);
    where.push(`d.status = $${values.length}`);
  }
};

const addTimeOverlapFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>,
  alias: string,
  startColumn: string,
  endColumn: string
): void => {
  const from = parseDateValue(query.from);
  const to = parseDateValue(query.to);

  if (from) {
    values.push(from);
    where.push(`${alias}.${SchemaUtils.quoteIdent(endColumn)} >= $${values.length}`);
  }
  if (to) {
    values.push(to);
    where.push(`${alias}.${SchemaUtils.quoteIdent(startColumn)} <= $${values.length}`);
  }
};

const addTimestampRangeFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>,
  expression: string
): void => {
  const from = parseDateValue(query.from);
  const to = parseDateValue(query.to);

  if (from) {
    values.push(from);
    where.push(`${expression} >= $${values.length}`);
  }
  if (to) {
    values.push(to);
    where.push(`${expression} <= $${values.length}`);
  }
};

const scopedSelect = (table: ChunkTable): string => {
  return `item.*,
    ${sourceAppVersionExpression()} AS source_app_version,
    ${sourcePackageNameExpression()} AS source_package_name,
    d.label AS source_device_label,
    d.status AS source_device_status,
    d.stable_device_key AS source_stable_device_key`;
};

const getRecentScopedRows = async (
  table: ChunkTable,
  deviceIds: string[],
  sortColumn: string
) => {
  return db.query(
    `SELECT ${scopedSelect(table)}
     FROM ${quoteTable(table)} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     WHERE item.device_id = ANY($1::text[])
     ORDER BY item.${SchemaUtils.quoteIdent(sortColumn)} DESC
     LIMIT 10`,
    [deviceIds]
  );
};

const uniqueSorted = (values: unknown[]): string[] => {
  return [...new Set(
    values
      .map((value) => String(value || "").trim())
      .filter(Boolean)
  )].sort((left, right) => left.localeCompare(right));
};

const querySourceOptions = async (deviceIds: string[]) => {
  const rows = await db.query<{
    app_version: string | null;
    package_name: string | null;
  }>(
    `SELECT DISTINCT app_version, package_name
     FROM (
       SELECT d.app_version AS app_version, d.package_name AS package_name
       FROM ${quoteTable("devices")} d
       WHERE d.id = ANY($1::text[])
       UNION ALL
       SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
       FROM ${quoteTable("location_chunks")} item
       JOIN ${quoteTable("devices")} d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
       UNION ALL
       SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
       FROM ${quoteTable("health_chunks")} item
       JOIN ${quoteTable("devices")} d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
       UNION ALL
       SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
       FROM ${quoteTable("runtime_log_chunks")} item
       JOIN ${quoteTable("devices")} d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
       UNION ALL
       SELECT ${sourceAppVersionExpression()} AS app_version, ${sourcePackageNameExpression()} AS package_name
       FROM ${quoteTable("device_snapshots")} item
       JOIN ${quoteTable("devices")} d ON d.id = item.device_id
       WHERE item.device_id = ANY($1::text[])
     ) source_options
     WHERE COALESCE(NULLIF(app_version, ''), NULLIF(package_name, '')) IS NOT NULL`,
    [deviceIds]
  );
  return {
    appVersions: uniqueSorted(rows.map((row) => row.app_version)),
    packageNames: uniqueSorted(rows.map((row) => row.package_name))
  };
};

const listScopedRows = async (
  req: Request,
  res: Response,
  table: ChunkTable,
  deviceId: string
): Promise<void> => {
  const scope = await resolveAdminDeviceScope(deviceId, req.query.scope);
  const columns = await getColumns(table);
  const columnMap = new Map(columns.map((column) => [column.name, column]));
  const defaultSort = DEFAULT_SORT_BY_TABLE[table];
  const pagination = parsePagination(req.query as Record<string, unknown>, {
    defaultSort,
    defaultOrder: "DESC"
  });
  const sortColumn = columnMap.has(pagination.sort) ? pagination.sort : defaultSort;
  const where = ["item.device_id = ANY($1::text[])"];
  const values: unknown[] = [scope.deviceIds];
  addDeviceInfoFilters(where, values, req.query as Record<string, unknown>);

  const rows = await db.query(
    `SELECT ${scopedSelect(table)}
     FROM ${quoteTable(table)} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     WHERE ${where.join(" AND ")}
     ORDER BY item.${SchemaUtils.quoteIdent(sortColumn)} ${pagination.order}
     LIMIT $${values.length + 1} OFFSET $${values.length + 2}`,
    [...values, pagination.perPage, pagination.offset]
  );
  const countRows = await db.query<{ count: number }>(
    `SELECT COUNT(*)::int AS count
     FROM ${quoteTable(table)} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     WHERE ${where.join(" AND ")}`,
    values
  );
  const total = Number(countRows[0]?.count || 0);

  res.set("X-Total-Count", String(total));
  res.set("Content-Range", getContentRange(table, total, pagination));
  res.json(rows);
};

const scopeDeviceSummary = (device: Record<string, unknown>) => ({
  id: device.id,
  stable_device_key: device.stable_device_key,
  label: device.label,
  device_kind: device.device_kind,
  platform: device.platform,
  vendor: device.vendor,
  model: device.model,
  os_version: device.os_version,
  app_version: device.app_version,
  package_name: device.package_name,
  status: device.status,
  last_seen_at: device.last_seen_at,
  last_location_at: device.last_location_at,
  last_health_at: device.last_health_at
});

const EVENT_TIME_SQL = `CASE
  WHEN event.value ? 't'
    AND event.value ->> 't' ~ '^\\d{4}-\\d{2}-\\d{2}'
  THEN (event.value ->> 't')::timestamptz
  ELSE item.recorded_end_at
END`;
const HEALTH_SAMPLE_TIME_SQL = `CASE
  WHEN sample.value ? 't'
    AND sample.value ->> 't' ~ '^\\d{4}-\\d{2}-\\d{2}'
  THEN (sample.value ->> 't')::timestamptz
  ELSE item.recorded_end_at
END`;

const jsonRecord = (value: unknown): AdminRecord => {
  return value && typeof value === "object" && !Array.isArray(value)
    ? value as AdminRecord
    : {};
};

const textArray = (value: unknown): string[] => {
  if (Array.isArray(value)) {
    return value
      .map((item) => String(item || "").trim())
      .filter(Boolean);
  }
  if (typeof value === "string") {
    return value.split(",").map((item) => item.trim()).filter(Boolean);
  }
  return [];
};

const eventField = (event: AdminRecord, context: AdminRecord, ...keys: string[]): unknown => {
  for (const key of keys) {
    const value = event[key] ?? context[key];
    if (value != null && value !== "") {
      return value;
    }
  }
  return null;
};

const runtimeEventResponse = (row: AdminRecord): AdminRecord => {
  const event = jsonRecord(row.event);
  const context = jsonRecord(event.context);
  const index = Number(row.event_index || 0);
  const tags = [
    ...new Set([
      ...textArray(event.tags),
      ...textArray(context.tags)
    ])
  ];

  return {
    id: `${row.chunk_id}:${index}`,
    chunk_id: row.chunk_id,
    chunk_key: row.chunk_key,
    event_index: index,
    device_id: row.device_id,
    source_device_id: row.device_id,
    source_app_version: row.source_app_version,
    source_package_name: row.source_package_name,
    source_device_label: row.source_device_label,
    source_device_status: row.source_device_status,
    t: event.t || row.event_time,
    level: event.level || row.max_level || "info",
    scope: event.scope || "runtime",
    message: event.message || "",
    tags,
    operation: eventField(event, context, "operation"),
    stage: eventField(event, context, "stage"),
    result: eventField(event, context, "result"),
    durationMs: eventField(event, context, "durationMs", "duration_ms"),
    adapterId: eventField(event, context, "adapterId", "adapter_id", "sourceAdapterId", "source_adapter_id"),
    sourcePackageName: eventField(event, context, "sourcePackageName", "source_package_name"),
    measuredAtIso: eventField(event, context, "measuredAtIso", "measured_at_iso"),
    receivedAtIso: eventField(event, context, "receivedAtIso", "received_at_iso"),
    localRecordId: eventField(event, context, "localRecordId", "local_record_id"),
    chunkKey: eventField(event, context, "chunkKey", "chunk_key"),
    snapshotKey: eventField(event, context, "snapshotKey", "snapshot_key"),
    error: eventField(event, context, "error"),
    stackTrace: eventField(event, context, "stackTrace", "stack_trace"),
    event,
    context,
    recorded_start_at: row.recorded_start_at,
    recorded_end_at: row.recorded_end_at,
    received_at: row.received_at
  };
};

const addRuntimeEventFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>
): void => {
  addTimestampRangeFilters(where, values, query, EVENT_TIME_SQL);
  const level = firstValue(query.level ?? query.logLevel ?? query.log_level);
  const eventScope = firstValue(query.scopeFilter ?? query.eventScope ?? query.logScope ?? query.log_scope);
  const tag = firstValue(query.tag ?? query.tags ?? query.logTag ?? query.log_tag);
  const text = firstValue(query.text ?? query.search ?? query.q);
  const operation = firstValue(query.operation);
  const stage = firstValue(query.stage);
  const result = firstValue(query.result);

  if (level) {
    values.push(level.toLowerCase());
    where.push(`LOWER(COALESCE(event.value ->> 'level', item.max_level)) = $${values.length}`);
  }
  if (eventScope) {
    values.push(`%${eventScope}%`);
    where.push(`COALESCE(event.value ->> 'scope', 'runtime') ILIKE $${values.length}`);
  }
  if (tag) {
    values.push(`%${tag}%`);
    where.push(`EXISTS (
      SELECT 1
      FROM jsonb_array_elements_text(
        CASE
          WHEN jsonb_typeof(event.value -> 'tags') = 'array' THEN event.value -> 'tags'
          WHEN jsonb_typeof(event.value #> '{context,tags}') = 'array' THEN event.value #> '{context,tags}'
          ELSE '[]'::jsonb
        END
      ) AS tag_item(value)
      WHERE tag_item.value ILIKE $${values.length}
    )`);
  }
  if (text) {
    values.push(`%${text}%`);
    where.push(`(
      COALESCE(event.value ->> 'message', '') ILIKE $${values.length}
      OR COALESCE(event.value ->> 'scope', '') ILIKE $${values.length}
      OR item.chunk_key ILIKE $${values.length}
      OR event.value::text ILIKE $${values.length}
    )`);
  }
  if (operation) {
    values.push(`%${operation}%`);
    where.push(`COALESCE(event.value ->> 'operation', event.value #>> '{context,operation}', '') ILIKE $${values.length}`);
  }
  if (stage) {
    values.push(`%${stage}%`);
    where.push(`COALESCE(event.value ->> 'stage', event.value #>> '{context,stage}', '') ILIKE $${values.length}`);
  }
  if (result) {
    values.push(`%${result}%`);
    where.push(`COALESCE(event.value ->> 'result', event.value #>> '{context,result}', '') ILIKE $${values.length}`);
  }
};

const queryRuntimeEvents = async (
  scope: Awaited<ReturnType<typeof resolveAdminDeviceScope>>,
  query: Record<string, unknown>,
  pagination = parsePagination(query, { defaultSort: "t", defaultOrder: "DESC", maxPerPage: 1000 })
) => {
  const where = ["item.device_id = ANY($1::text[])"];
  const values: unknown[] = [scope.deviceIds];
  addDeviceInfoFilters(where, values, query);
  addRuntimeEventFilters(where, values, query);
  const order = pagination.order;

  const rows = await db.query<AdminRecord>(
    `SELECT
       item.id AS chunk_id,
       item.device_id,
       ${sourceAppVersionExpression()} AS source_app_version,
       ${sourcePackageNameExpression()} AS source_package_name,
       d.label AS source_device_label,
       d.status AS source_device_status,
       item.chunk_key,
       item.recorded_start_at,
       item.recorded_end_at,
       item.received_at,
       item.max_level,
       (event.event_index - 1)::int AS event_index,
       event.value AS event,
       ${EVENT_TIME_SQL} AS event_time
     FROM ${quoteTable("runtime_log_chunks")} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     CROSS JOIN LATERAL jsonb_array_elements(
       CASE WHEN jsonb_typeof(item.events) = 'array' THEN item.events ELSE '[]'::jsonb END
     ) WITH ORDINALITY AS event(value, event_index)
     WHERE ${where.join(" AND ")}
     ORDER BY ${EVENT_TIME_SQL} ${order}, item.id ${order}, event.event_index ${order}
     LIMIT $${values.length + 1} OFFSET $${values.length + 2}`,
    [...values, pagination.perPage, pagination.offset]
  );
  const countRows = await db.query<{ count: number }>(
    `SELECT COUNT(*)::int AS count
     FROM ${quoteTable("runtime_log_chunks")} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     CROSS JOIN LATERAL jsonb_array_elements(
       CASE WHEN jsonb_typeof(item.events) = 'array' THEN item.events ELSE '[]'::jsonb END
     ) WITH ORDINALITY AS event(value, event_index)
     WHERE ${where.join(" AND ")}`,
    values
  );

  return {
    data: rows.map(runtimeEventResponse),
    total: Number(countRows[0]?.count || 0),
    pagination
  };
};

const queryWindowLocationChunks = async (
  scope: Awaited<ReturnType<typeof resolveAdminDeviceScope>>,
  query: Record<string, unknown>
) => {
  const where = ["item.device_id = ANY($1::text[])"];
  const values: unknown[] = [scope.deviceIds];
  addDeviceInfoFilters(where, values, query);
  addTimeOverlapFilters(where, values, query, "item", "recorded_start_at", "recorded_end_at");
  const limit = parseLimit(query.locationLimit ?? query.limit, 200, 1000);
  const chronological = hasTimeRange(query);
  const rows = await db.query<AdminRecord>(
    `SELECT ${scopedSelect("location_chunks")}
     FROM ${quoteTable("location_chunks")} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     WHERE ${where.join(" AND ")}
     ORDER BY item.recorded_end_at ${chronological ? "ASC" : "DESC"}
     LIMIT $${values.length + 1}`,
    [...values, limit]
  );
  return chronological ? rows : rows.reverse();
};

const queryWindowHealthSamples = async (
  scope: Awaited<ReturnType<typeof resolveAdminDeviceScope>>,
  query: Record<string, unknown>
) => {
  const where = ["item.device_id = ANY($1::text[])"];
  const values: unknown[] = [scope.deviceIds];
  addDeviceInfoFilters(where, values, query);
  addTimestampRangeFilters(where, values, query, HEALTH_SAMPLE_TIME_SQL);
  const limit = parseLimit(query.healthLimit ?? query.limit, 500, 2000);
  const chronological = hasTimeRange(query);
  const rows = await db.query<AdminRecord>(
    `SELECT
       item.id AS chunk_id,
       item.device_id AS source_device_id,
       item.source_adapter_id AS chunk_source_adapter_id,
       ${sourceAppVersionExpression()} AS source_app_version,
       ${sourcePackageNameExpression()} AS source_package_name,
       d.label AS source_device_label,
       d.status AS source_device_status,
       item.chunk_key,
       item.recorded_start_at,
       item.recorded_end_at,
       (sample.sample_index - 1)::int AS sample_index,
       sample.value AS sample,
       ${HEALTH_SAMPLE_TIME_SQL} AS sample_time
     FROM ${quoteTable("health_chunks")} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     CROSS JOIN LATERAL jsonb_array_elements(
       CASE WHEN jsonb_typeof(item.samples) = 'array' THEN item.samples ELSE '[]'::jsonb END
     ) WITH ORDINALITY AS sample(value, sample_index)
     WHERE ${where.join(" AND ")}
     ORDER BY ${HEALTH_SAMPLE_TIME_SQL} ${chronological ? "ASC" : "DESC"}
     LIMIT $${values.length + 1}`,
    [...values, limit]
  );

  const mapped = rows.map((row) => {
    const sample = jsonRecord(row.sample);
    const index = Number(row.sample_index || 0);
    return {
      id: `${row.chunk_id}:${index}`,
      chunk_id: row.chunk_id,
      chunk_key: row.chunk_key,
      sample_index: index,
      source_device_id: row.source_device_id,
      source_adapter_id: sample.sourceAdapterId ?? sample.source_adapter_id ?? row.chunk_source_adapter_id,
      chunk_source_adapter_id: row.chunk_source_adapter_id,
      source_app_version: row.source_app_version,
      source_package_name: row.source_package_name,
      source_device_label: row.source_device_label,
      source_device_status: row.source_device_status,
      timestamp: sample.t || row.sample_time,
      heart_rate: sample.hr ?? sample.heart_rate ?? null,
      spo2: sample.spo2 ?? null,
      steps: sample.steps ?? null,
      battery: sample.battery ?? null,
      source: sample.source ?? null,
      sample,
      recorded_start_at: row.recorded_start_at,
      recorded_end_at: row.recorded_end_at
    };
  });
  return chronological ? mapped : mapped.reverse();
};

const queryWindowSnapshots = async (
  scope: Awaited<ReturnType<typeof resolveAdminDeviceScope>>,
  query: Record<string, unknown>
) => {
  const where = ["item.device_id = ANY($1::text[])"];
  const values: unknown[] = [scope.deviceIds];
  addDeviceInfoFilters(where, values, query);
  addTimestampRangeFilters(where, values, query, "item.recorded_at");
  const limit = parseLimit(query.snapshotLimit ?? query.limit, 100, 500);
  const chronological = hasTimeRange(query);
  const rows = await db.query<AdminRecord>(
    `SELECT ${scopedSelect("device_snapshots")}
     FROM ${quoteTable("device_snapshots")} item
     JOIN ${quoteTable("devices")} d ON d.id = item.device_id
     WHERE ${where.join(" AND ")}
     ORDER BY item.recorded_at ${chronological ? "ASC" : "DESC"}
     LIMIT $${values.length + 1}`,
    [...values, limit]
  );
  return chronological ? rows : rows.reverse();
};

const pointTimeInRange = (
  timestamp: unknown,
  from: Date | null,
  to: Date | null
): boolean => {
  if (!from && !to) {
    return true;
  }
  const parsed = parseDateValue(timestamp);
  if (!parsed) {
    return true;
  }
  return (!from || parsed >= from) && (!to || parsed <= to);
};

const locationPointsFromChunks = (
  chunks: AdminRecord[],
  query: Record<string, unknown>
): AdminRecord[] => {
  const from = parseDateValue(query.from);
  const to = parseDateValue(query.to);

  return chunks.flatMap((chunk) => {
    const points = Array.isArray(chunk.points) ? chunk.points : [];
    return points
      .map((rawPoint: unknown, index: number): AdminRecord | null => {
        const point = jsonRecord(rawPoint);
        const timestamp = point.t ?? null;
        if (!pointTimeInRange(timestamp, from, to)) {
          return null;
        }
        return {
          id: `${chunk.id}:point:${index}`,
          chunk_id: chunk.id,
          chunk_key: chunk.chunk_key,
          point_index: index,
          device_id: chunk.device_id,
          source_device_id: chunk.device_id,
          source_adapter_id: point.sourceAdapterId ?? point.source_adapter_id ?? chunk.source_adapter_id ?? null,
          chunk_source_adapter_id: chunk.source_adapter_id ?? null,
          local_device_id: point.localDeviceId ?? point.local_device_id ?? null,
          linked_device_id: point.linkedDeviceId ?? point.linked_device_id ?? null,
          source_app_version: chunk.source_app_version,
          source_package_name: chunk.source_package_name,
          source_device_label: chunk.source_device_label,
          source_device_status: chunk.source_device_status,
          timestamp,
          lat: point.lat ?? point.latitude ?? null,
          lon: point.lon ?? point.longitude ?? null,
          accuracy_m: point.acc ?? point.accuracy ?? null,
          provider: point.p ?? point.provider ?? null,
          speed: point.sp ?? point.speed ?? null,
          altitude: point.alt ?? point.altitude ?? null,
          bearing: point.bearing ?? null,
          point,
          recorded_start_at: chunk.recorded_start_at,
          recorded_end_at: chunk.recorded_end_at
        };
      })
      .filter((point): point is AdminRecord => point != null);
  });
};

router.get("/", async (req, res, next) => {
  try {
    await listRows(req, res, "device_diagnostics_latest");
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId", async (req, res, next) => {
  try {
    const { deviceId } = req.params;
    const scope = await resolveAdminDeviceScope(deviceId, req.query.scope);
    const deviceRows = await db.query(
      `SELECT d.*, u.external_user_key, u.display_name AS owner_display_name, u.phone AS owner_phone
       FROM ${quoteTable("devices")} d
       LEFT JOIN ${quoteTable("users")} u ON u.id = d.owner_user_id
       WHERE d.id = $1
       LIMIT 1`,
      [deviceId]
    );

    if (!deviceRows[0]) {
      res.status(404).json({ message: "Device not found" });
      return;
    }

    const [
      diagnosticsRows,
      mapRows,
      countRows,
      locationChunks,
      healthChunks,
      runtimeLogChunks,
      snapshots,
      sourceOptions
    ] = await Promise.all([
      db.query(
        `SELECT *
         FROM ${quoteTable("device_diagnostics_latest")}
         WHERE device_id = ANY($1::text[])
         ORDER BY COALESCE(latest_snapshot_at, latest_log_at, last_seen_at, updated_at) DESC
         LIMIT 1`,
        [scope.deviceIds]
      ),
      db.query(
        `SELECT *
         FROM ${quoteTable("device_map_latest")}
         WHERE device_id = ANY($1::text[])
         ORDER BY COALESCE(latest_location_at, last_seen_at, updated_at) DESC
         LIMIT 1`,
        [scope.deviceIds]
      ),
      db.query<{ source: string; count: number }>(
        `SELECT 'location_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("location_chunks")} WHERE device_id = ANY($1::text[])
         UNION ALL
         SELECT 'health_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("health_chunks")} WHERE device_id = ANY($1::text[])
         UNION ALL
         SELECT 'runtime_log_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("runtime_log_chunks")} WHERE device_id = ANY($1::text[])
         UNION ALL
         SELECT 'device_snapshots' AS source, COUNT(*)::int AS count FROM ${quoteTable("device_snapshots")} WHERE device_id = ANY($1::text[])`,
        [scope.deviceIds]
      ),
      getRecentScopedRows("location_chunks", scope.deviceIds, "recorded_end_at"),
      getRecentScopedRows("health_chunks", scope.deviceIds, "recorded_end_at"),
      getRecentScopedRows("runtime_log_chunks", scope.deviceIds, "recorded_end_at"),
      getRecentScopedRows("device_snapshots", scope.deviceIds, "recorded_at"),
      querySourceOptions(scope.deviceIds)
    ]);

    const counts = Object.fromEntries(countRows.map((row) => [row.source, Number(row.count)]));

    res.json({
      id: deviceRows[0].id,
      device: deviceRows[0],
      diagnostics: diagnosticsRows[0] || null,
      mapLatest: mapRows[0] || null,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds,
        devices: scope.devices.map((device) =>
          scopeDeviceSummary(device as Record<string, unknown>)
        )
      },
      filterOptions: sourceOptions,
      counts,
      recent: {
        locationChunks,
        healthChunks,
        runtimeLogChunks,
        snapshots
      }
    });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/location-chunks", async (req, res, next) => {
  try {
    await listScopedRows(req, res, "location_chunks", req.params.deviceId);
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/health-chunks", async (req, res, next) => {
  try {
    await listScopedRows(req, res, "health_chunks", req.params.deviceId);
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/runtime-log-chunks", async (req, res, next) => {
  try {
    await listScopedRows(req, res, "runtime_log_chunks", req.params.deviceId);
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/runtime-events", async (req, res, next) => {
  try {
    const scope = await resolveAdminDeviceScope(req.params.deviceId, req.query.scope);
    const result = await queryRuntimeEvents(scope, req.query as Record<string, unknown>);

    res.set("X-Total-Count", String(result.total));
    res.set("Content-Range", getContentRange("runtime-events", result.total, result.pagination));
    res.json({
      device_id: req.params.deviceId,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds
      },
      data: result.data,
      total: result.total
    });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/snapshots", async (req, res, next) => {
  try {
    await listScopedRows(req, res, "device_snapshots", req.params.deviceId);
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/diagnostic-window", async (req, res, next) => {
  try {
    const query = req.query as Record<string, unknown>;
    const scope = await resolveAdminDeviceScope(req.params.deviceId, req.query.scope);
    const chronological = hasTimeRange(query);
    const runtimePagination = parsePagination(
      {
        ...query,
        page: 1,
        perPage: query.runtimeLimit ?? query.perPage ?? 500,
        order: chronological ? "ASC" : "DESC"
      },
      { defaultSort: "t", defaultOrder: chronological ? "ASC" : "DESC", maxPerPage: 2000 }
    );
    const [
      locationChunks,
      healthSamples,
      runtimeEvents,
      snapshots,
      sourceOptions
    ] = await Promise.all([
      queryWindowLocationChunks(scope, query),
      queryWindowHealthSamples(scope, query),
      queryRuntimeEvents(scope, query, runtimePagination),
      queryWindowSnapshots(scope, query),
      querySourceOptions(scope.deviceIds)
    ]);

    const locationPoints = locationPointsFromChunks(locationChunks, query);
    const runtimeEventRows = chronological
      ? runtimeEvents.data
      : [...runtimeEvents.data].reverse();

    res.json({
      device_id: req.params.deviceId,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds,
        devices: scope.devices.map((device) =>
          scopeDeviceSummary(device as Record<string, unknown>)
        )
      },
      filters: {
        from: firstValue(query.from) || null,
        to: firstValue(query.to) || null,
        level: firstValue(query.level ?? query.logLevel ?? query.log_level) || null,
        eventScope: firstValue(query.scopeFilter ?? query.eventScope ?? query.logScope ?? query.log_scope) || null,
        tag: firstValue(query.tag ?? query.tags ?? query.logTag ?? query.log_tag) || null,
        text: firstValue(query.text ?? query.search ?? query.q) || null,
        operation: firstValue(query.operation) || null,
        stage: firstValue(query.stage) || null,
        result: firstValue(query.result) || null
      },
      filterOptions: sourceOptions,
      locationChunks,
      locationPoints,
      healthSamples,
      runtimeEvents: runtimeEventRows,
      runtimeEventsTotal: runtimeEvents.total,
      snapshots,
      counts: {
        locationChunks: locationChunks.length,
        locationPoints: locationPoints.length,
        healthSamples: healthSamples.length,
        runtimeEvents: runtimeEventRows.length,
        snapshots: snapshots.length
      }
    });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/policy", async (req, res, next) => {
  try {
    const policy = await getDeviceRuntimePolicy(req.params.deviceId);
    res.json({ ok: true, policy });
  } catch (error) {
    next(error);
  }
});

router.patch("/:deviceId/policy", async (req, res, next) => {
  try {
    const policy = await updateDeviceRuntimePolicy(req.params.deviceId, req.body);
    res.json({ ok: true, policy });
  } catch (error) {
    next(error);
  }
});

export default router;
