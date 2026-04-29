import { Router } from "express";
import db from "../../database/connection";
import SchemaUtils from "../../database/schemaUtils";

const router = Router();
const SCHEMA = SchemaUtils.getSchemaName();

type GeoJsonGeometry =
  | { type: "LineString"; coordinates: number[][] }
  | { type: "Point"; coordinates: number[] };

interface LocationChunkRow {
  id: string;
  chunk_key: string;
  recorded_start_at: Date;
  recorded_end_at: Date;
  point_count: number;
  first_latitude: number;
  first_longitude: number;
  last_latitude: number;
  last_longitude: number;
  min_accuracy_m: number | null;
  max_accuracy_m: number | null;
  bbox: unknown;
  path_geojson: unknown;
  points: unknown;
}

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

const parseLimit = (value: unknown): number => {
  const parsed = Number.parseInt(firstValue(value) || "", 10);
  if (!Number.isFinite(parsed) || parsed < 1) {
    return 20;
  }
  return Math.min(parsed, 100);
};

const numberOrNull = (value: unknown): number | null => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const isCoordinate = (value: unknown): value is number[] => {
  return (
    Array.isArray(value) &&
    value.length >= 2 &&
    typeof value[0] === "number" &&
    typeof value[1] === "number" &&
    Number.isFinite(value[0]) &&
    Number.isFinite(value[1])
  );
};

const isLineString = (value: unknown): value is { type: "LineString"; coordinates: number[][] } => {
  return (
    Boolean(value) &&
    typeof value === "object" &&
    (value as any).type === "LineString" &&
    Array.isArray((value as any).coordinates) &&
    (value as any).coordinates.every(isCoordinate)
  );
};

const isPoint = (value: unknown): value is { type: "Point"; coordinates: number[] } => {
  return (
    Boolean(value) &&
    typeof value === "object" &&
    (value as any).type === "Point" &&
    isCoordinate((value as any).coordinates)
  );
};

const geometryFromPathGeojson = (value: unknown): GeoJsonGeometry | null => {
  if (isLineString(value) || isPoint(value)) {
    return value;
  }

  if (value && typeof value === "object" && (value as any).type === "Feature") {
    return geometryFromPathGeojson((value as any).geometry);
  }

  return null;
};

const geometryFromPoints = (row: LocationChunkRow): GeoJsonGeometry | null => {
  if (Array.isArray(row.points)) {
    const coordinates = row.points
      .map((point) => {
        if (!point || typeof point !== "object") {
          return null;
        }
        const lon = numberOrNull((point as any).lon ?? (point as any).longitude);
        const lat = numberOrNull((point as any).lat ?? (point as any).latitude);
        return lon == null || lat == null ? null : [lon, lat];
      })
      .filter((coordinate): coordinate is number[] => coordinate != null);

    if (coordinates.length > 1) {
      return { type: "LineString", coordinates };
    }
    if (coordinates.length === 1) {
      return { type: "Point", coordinates: coordinates[0] };
    }
  }

  const first = [Number(row.first_longitude), Number(row.first_latitude)];
  const last = [Number(row.last_longitude), Number(row.last_latitude)];
  if (isCoordinate(first) && isCoordinate(last)) {
    if (first[0] === last[0] && first[1] === last[1]) {
      return { type: "Point", coordinates: last };
    }
    return { type: "LineString", coordinates: [first, last] };
  }

  return null;
};

const getCoordinates = (geometry: GeoJsonGeometry | null): number[][] => {
  if (!geometry) {
    return [];
  }
  if (geometry.type === "Point") {
    return [geometry.coordinates];
  }
  return geometry.coordinates;
};

router.get("/devices/:deviceId/location-geojson", async (req, res, next) => {
  try {
    const values: unknown[] = [req.params.deviceId];
    const where = ["device_id = $1"];
    const chunkId = firstValue(req.query.chunkId);
    const from = firstValue(req.query.from);
    const to = firstValue(req.query.to);

    if (chunkId) {
      values.push(chunkId);
      where.push(`id = $${values.length}`);
    }

    if (from) {
      const parsed = new Date(from);
      if (!Number.isNaN(parsed.getTime())) {
        values.push(parsed);
        where.push(`recorded_end_at >= $${values.length}`);
      }
    }

    if (to) {
      const parsed = new Date(to);
      if (!Number.isNaN(parsed.getTime())) {
        values.push(parsed);
        where.push(`recorded_end_at <= $${values.length}`);
      }
    }

    const limit = chunkId ? 1 : parseLimit(req.query.limit);
    const rows = await db.query<LocationChunkRow>(
      `SELECT
         id,
         chunk_key,
         recorded_start_at,
         recorded_end_at,
         point_count,
         first_latitude,
         first_longitude,
         last_latitude,
         last_longitude,
         min_accuracy_m,
         max_accuracy_m,
         bbox,
         path_geojson,
         points
       FROM ${quoteTable("location_chunks")}
       WHERE ${where.join(" AND ")}
       ORDER BY recorded_end_at DESC
       LIMIT $${values.length + 1}`,
      [...values, limit]
    );

    const features = rows.map((row) => {
      const geometry = geometryFromPathGeojson(row.path_geojson) || geometryFromPoints(row);
      return {
        type: "Feature" as const,
        id: row.id,
        geometry,
        properties: {
          chunk_id: row.id,
          chunk_key: row.chunk_key,
          recorded_start_at: row.recorded_start_at,
          recorded_end_at: row.recorded_end_at,
          point_count: row.point_count,
          min_accuracy_m: row.min_accuracy_m,
          max_accuracy_m: row.max_accuracy_m,
          bbox: row.bbox
        }
      };
    });

    res.json({
      type: "FeatureCollection",
      device_id: req.params.deviceId,
      features,
      fallbackCoordinates: features.flatMap((feature) => getCoordinates(feature.geometry))
    });
  } catch (error) {
    next(error);
  }
});

export default router;
