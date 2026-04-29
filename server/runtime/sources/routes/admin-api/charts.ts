import { Router } from "express";
import db from "../../database/connection";
import SchemaUtils from "../../database/schemaUtils";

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

const numberOrNull = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

router.get("/devices/:deviceId/health", async (req, res, next) => {
  try {
    const values: unknown[] = [req.params.deviceId];
    const where = ["hc.device_id = $1"];
    addDateRange(where, values, req.query as Record<string, unknown>, "recorded_end_at");
    const limit = parseLimit(req.query.limit, 500, 2000);

    const rows = await db.query<{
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
        chunk_key: row.chunk_key,
        timestamp: row.sample_time || row.recorded_end_at.toISOString(),
        heart_rate: numberOrNull(row.heart_rate),
        spo2: numberOrNull(row.spo2),
        steps: numberOrNull(row.steps),
        battery: numberOrNull(row.battery),
        source: row.source
      }))
      .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));

    res.json({ device_id: req.params.deviceId, points });
  } catch (error) {
    next(error);
  }
});

router.get("/devices/:deviceId/location-volume", async (req, res, next) => {
  try {
    const values: unknown[] = [req.params.deviceId];
    const where = ["device_id = $1"];
    addDateRange(where, values, req.query as Record<string, unknown>, "recorded_end_at");
    const limit = parseLimit(req.query.limit, 240, 1000);

    const rows = await db.query<{
      chunk_id: string;
      chunk_key: string;
      recorded_start_at: Date;
      recorded_end_at: Date;
      point_count: number;
      min_accuracy_m: number | null;
      max_accuracy_m: number | null;
    }>(
      `SELECT
         id AS chunk_id,
         chunk_key,
         recorded_start_at,
         recorded_end_at,
         point_count,
         min_accuracy_m,
         max_accuracy_m
       FROM ${quoteTable("location_chunks")}
       WHERE ${where.join(" AND ")}
       ORDER BY recorded_end_at DESC
       LIMIT $${values.length + 1}`,
      [...values, limit]
    );

    const points = rows
      .map((row) => ({
        id: row.chunk_id,
        chunk_id: row.chunk_id,
        chunk_key: row.chunk_key,
        timestamp: row.recorded_end_at.toISOString(),
        recorded_start_at: row.recorded_start_at,
        recorded_end_at: row.recorded_end_at,
        point_count: Number(row.point_count || 0),
        min_accuracy_m: numberOrNull(row.min_accuracy_m),
        max_accuracy_m: numberOrNull(row.max_accuracy_m)
      }))
      .sort((a, b) => Date.parse(a.timestamp) - Date.parse(b.timestamp));

    res.json({ device_id: req.params.deviceId, points });
  } catch (error) {
    next(error);
  }
});

export default router;
