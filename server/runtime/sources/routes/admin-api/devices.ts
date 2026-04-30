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
    where.push(`d.app_version ILIKE $${values.length}`);
  }
  if (packageName) {
    values.push(`%${packageName}%`);
    where.push(`d.package_name ILIKE $${values.length}`);
  }
  if (status) {
    values.push(status);
    where.push(`d.status = $${values.length}`);
  }
};

const scopedSelect = (table: ChunkTable): string => {
  return `item.*,
    d.app_version AS source_app_version,
    d.package_name AS source_package_name,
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
      snapshots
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
      getRecentScopedRows("device_snapshots", scope.deviceIds, "recorded_at")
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

router.get("/:deviceId/snapshots", async (req, res, next) => {
  try {
    await listScopedRows(req, res, "device_snapshots", req.params.deviceId);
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
