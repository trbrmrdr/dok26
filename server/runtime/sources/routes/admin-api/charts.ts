import { Router } from "express";
import db from "../../database/connection";
import SchemaUtils from "../../database/schemaUtils";
import { resolveAdminDeviceScope } from "../../services/devices.service";

const router = Router();
const SCHEMA = SchemaUtils.getSchemaName();

const quoteTable = (table: string): string => {
  return `${SchemaUtils.quoteIdent(SCHEMA)}.${SchemaUtils.quoteIdent(table)}`;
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

const addDateRange = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>,
  column: string
): void => {
  const from = firstValue(query.from ?? query[`${column}_from`]);
  const to = firstValue(query.to ?? query[`${column}_to`]);

  if (from) {
    const parsed = new Date(from);
    if (!Number.isNaN(parsed.getTime())) {
      values.push(parsed);
      where.push(`${SchemaUtils.quoteIdent(column)} >= $${values.length}`);
    }
  }

  if (to) {
    const parsed = new Date(to);
    if (!Number.isNaN(parsed.getTime())) {
      values.push(parsed);
      where.push(`${SchemaUtils.quoteIdent(column)} <= $${values.length}`);
    }
  }
};

const addDeviceInfoFilters = (
  where: string[],
  values: unknown[],
  query: Record<string, unknown>,
  sourceAlias: string
): void => {
  const appVersion = firstValue(query.appVersion ?? query.app_version);
  const packageName = firstValue(query.packageName ?? query.package_name);
  const status = firstValue(query.status);
  const sourceDeviceId = firstValue(
    query.sourceDeviceId ?? query.source_device_id
  );
  const sourceAppVersion = `COALESCE(NULLIF(${sourceAlias}.source_app_version, ''), d.app_version)`;
  const sourcePackageName = `COALESCE(NULLIF(${sourceAlias}.source_package_name, ''), d.package_name)`;

  if (sourceDeviceId) {
    values.push(sourceDeviceId);
    where.push(`${sourceAlias}.device_id = $${values.length}`);
  }
  if (appVersion) {
    values.push(`%${appVersion}%`);
    where.push(`${sourceAppVersion} ILIKE $${values.length}`);
  }
  if (packageName) {
    values.push(`%${packageName}%`);
    where.push(`${sourcePackageName} ILIKE $${values.length}`);
  }
  if (status) {
    values.push(status);
    where.push(`d.status = $${values.length}`);
  }
};

const numberOrNull = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

router.get("/devices/:deviceId/health", async (req, res, next) => {
  try {
    const scope = await resolveAdminDeviceScope(req.params.deviceId, req.query.scope);
    const values: unknown[] = [scope.deviceIds];
    const where = ["hc.device_id = ANY($1::text[])"];
    addDateRange(where, values, req.query as Record<string, unknown>, "recorded_end_at");
    addDeviceInfoFilters(where, values, req.query as Record<string, unknown>, "hc");
    const limit = parseLimit(req.query.limit, 500, 2000);

    const rows = await db.query<{
      source_device_id: string;
      source_app_version: string | null;
      source_package_name: string | null;
      source_device_label: string | null;
      source_device_status: string | null;
      source_adapter_id: string | null;
      chunk_source_adapter_id: string | null;
      chunk_id: string;
      chunk_key: string;
      recorded_start_at: Date;
      recorded_end_at: Date;
      sample_time: string | null;
      heart_rate: string | null;
      spo2: string | null;
      steps: string | null;
      battery: string | null;
      source: string | null;
    }>(
      `SELECT
         hc.id AS chunk_id,
         hc.device_id AS source_device_id,
         COALESCE(sample.value ->> 'sourceAdapterId', sample.value ->> 'source_adapter_id', hc.source_adapter_id) AS source_adapter_id,
         hc.source_adapter_id AS chunk_source_adapter_id,
         COALESCE(NULLIF(hc.source_app_version, ''), d.app_version) AS source_app_version,
         COALESCE(NULLIF(hc.source_package_name, ''), d.package_name) AS source_package_name,
         d.label AS source_device_label,
         d.status AS source_device_status,
         hc.chunk_key,
         hc.recorded_start_at,
         hc.recorded_end_at,
         sample.value ->> 't' AS sample_time,
         sample.value ->> 'hr' AS heart_rate,
         sample.value ->> 'spo2' AS spo2,
         sample.value ->> 'steps' AS steps,
         sample.value ->> 'battery' AS battery,
         sample.value ->> 'source' AS source
       FROM ${quoteTable("health_chunks")} hc
       JOIN ${quoteTable("devices")} d ON d.id = hc.device_id
       CROSS JOIN LATERAL jsonb_array_elements(
         CASE WHEN jsonb_typeof(hc.samples) = 'array' THEN hc.samples ELSE '[]'::jsonb END
       ) AS sample(value)
       WHERE ${where.join(" AND ")}
       ORDER BY hc.recorded_end_at DESC
       LIMIT $${values.length + 1}`,
      [...values, limit]
    );

    const points = rows
      .map((row) => ({
        id: `${row.chunk_id}:${row.sample_time || row.recorded_end_at.toISOString()}`,
        chunk_id: row.chunk_id,
        source_device_id: row.source_device_id,
        source_adapter_id: row.source_adapter_id,
        chunk_source_adapter_id: row.chunk_source_adapter_id,
        source_app_version: row.source_app_version,
        source_package_name: row.source_package_name,
        source_device_label: row.source_device_label,
        source_device_status: row.source_device_status,
        chunk_key: row.chunk_key,
        timestamp: row.sample_time || row.recorded_end_at.toISOString(),
        heart_rate: numberOrNull(row.heart_rate),
        spo2: numberOrNull(row.spo2),
        steps: numberOrNull(row.steps),
        battery: numberOrNull(row.battery),
        source: row.source
      }))
      .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));

    res.json({
      device_id: req.params.deviceId,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds
      },
      points
    });
  } catch (error) {
    next(error);
  }
});

router.get("/devices/:deviceId/location-volume", async (req, res, next) => {
  try {
    const scope = await resolveAdminDeviceScope(req.params.deviceId, req.query.scope);
    const values: unknown[] = [scope.deviceIds];
    const where = ["lc.device_id = ANY($1::text[])"];
    addDateRange(where, values, req.query as Record<string, unknown>, "recorded_end_at");
    addDeviceInfoFilters(where, values, req.query as Record<string, unknown>, "lc");
    const limit = parseLimit(req.query.limit, 240, 1000);

    const rows = await db.query<{
      source_device_id: string;
      source_app_version: string | null;
      source_package_name: string | null;
      source_device_label: string | null;
      source_device_status: string | null;
      source_adapter_id: string | null;
      chunk_id: string;
      chunk_key: string;
      recorded_start_at: Date;
      recorded_end_at: Date;
      point_count: number;
      min_accuracy_m: number | null;
      max_accuracy_m: number | null;
    }>(
      `SELECT
         lc.id AS chunk_id,
         lc.device_id AS source_device_id,
         lc.source_adapter_id,
         COALESCE(NULLIF(lc.source_app_version, ''), d.app_version) AS source_app_version,
         COALESCE(NULLIF(lc.source_package_name, ''), d.package_name) AS source_package_name,
         d.label AS source_device_label,
         d.status AS source_device_status,
         lc.chunk_key,
         lc.recorded_start_at,
         lc.recorded_end_at,
         lc.point_count,
         lc.min_accuracy_m,
         lc.max_accuracy_m
       FROM ${quoteTable("location_chunks")} lc
       JOIN ${quoteTable("devices")} d ON d.id = lc.device_id
       WHERE ${where.join(" AND ")}
       ORDER BY lc.recorded_end_at DESC
       LIMIT $${values.length + 1}`,
      [...values, limit]
    );

    const points = rows
      .map((row) => ({
        id: row.chunk_id,
        chunk_id: row.chunk_id,
        source_device_id: row.source_device_id,
        source_adapter_id: row.source_adapter_id,
        source_app_version: row.source_app_version,
        source_package_name: row.source_package_name,
        source_device_label: row.source_device_label,
        source_device_status: row.source_device_status,
        chunk_key: row.chunk_key,
        timestamp: row.recorded_end_at.toISOString(),
        recorded_start_at: row.recorded_start_at,
        recorded_end_at: row.recorded_end_at,
        point_count: Number(row.point_count || 0),
        min_accuracy_m: numberOrNull(row.min_accuracy_m),
        max_accuracy_m: numberOrNull(row.max_accuracy_m)
      }))
      .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));

    res.json({
      device_id: req.params.deviceId,
      scope: {
        mode: scope.scope,
        deviceIds: scope.deviceIds
      },
      points
    });
  } catch (error) {
    next(error);
  }
});

export default router;
