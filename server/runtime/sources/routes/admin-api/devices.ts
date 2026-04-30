import { Request, Response, Router } from "express";
import db from "../../database/connection";
import SchemaUtils, { ColumnMetadata } from "../../database/schemaUtils";
import {
  getDeviceRuntimePolicy,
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
      db.query(`SELECT * FROM ${quoteTable("device_diagnostics_latest")} WHERE device_id = $1 LIMIT 1`, [deviceId]),
      db.query(`SELECT * FROM ${quoteTable("device_map_latest")} WHERE device_id = $1 LIMIT 1`, [deviceId]),
      db.query<{ source: string; count: number }>(
        `SELECT 'location_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("location_chunks")} WHERE device_id = $1
         UNION ALL
         SELECT 'health_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("health_chunks")} WHERE device_id = $1
         UNION ALL
         SELECT 'runtime_log_chunks' AS source, COUNT(*)::int AS count FROM ${quoteTable("runtime_log_chunks")} WHERE device_id = $1
         UNION ALL
         SELECT 'device_snapshots' AS source, COUNT(*)::int AS count FROM ${quoteTable("device_snapshots")} WHERE device_id = $1`,
        [deviceId]
      ),
      getRecentRows("location_chunks", deviceId, "recorded_end_at"),
      getRecentRows("health_chunks", deviceId, "recorded_end_at"),
      getRecentRows("runtime_log_chunks", deviceId, "recorded_end_at"),
      getRecentRows("device_snapshots", deviceId, "recorded_at")
    ]);

    const counts = Object.fromEntries(countRows.map((row) => [row.source, Number(row.count)]));

    res.json({
      id: deviceRows[0].id,
      device: deviceRows[0],
      diagnostics: diagnosticsRows[0] || null,
      mapLatest: mapRows[0] || null,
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
    await listRows(req, res, "location_chunks", { device_id: req.params.deviceId });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/health-chunks", async (req, res, next) => {
  try {
    await listRows(req, res, "health_chunks", { device_id: req.params.deviceId });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/runtime-log-chunks", async (req, res, next) => {
  try {
    await listRows(req, res, "runtime_log_chunks", { device_id: req.params.deviceId });
  } catch (error) {
    next(error);
  }
});

router.get("/:deviceId/snapshots", async (req, res, next) => {
  try {
    await listRows(req, res, "device_snapshots", { device_id: req.params.deviceId });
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
