import { NextFunction, Request, Response, Router } from "express";
import db from "../../database/connection";
import SchemaUtils, { ColumnMetadata } from "../../database/schemaUtils";
import { buildAdminWhereClause, parseAdminFilters } from "../../utils/filters";
import { getContentRange, parsePagination } from "../../utils/pagination";

const router = Router();

const DATE_TYPES = new Set(["date"]);
const TIMESTAMP_TYPES = new Set(["timestamp without time zone", "timestamp with time zone"]);
const JSON_TYPES = new Set(["json", "jsonb"]);
const READ_ONLY_RESOURCES = new Set(["device_map_latest", "device_diagnostics_latest"]);

interface ResourceRef {
  schema: string;
  table: string;
}

const parseResourceRef = (resource: string): ResourceRef => {
  const [schema, table] = resource.includes(".")
    ? resource.split(".", 2)
    : [SchemaUtils.getSchemaName(), resource];

  if (!schema || !table || !SchemaUtils.isAllowed(schema, table)) {
    const error = new Error("Forbidden");
    (error as any).status = 403;
    throw error;
  }

  return { schema, table };
};

const quoteResource = ({ schema, table }: ResourceRef): string => {
  return `${SchemaUtils.quoteIdent(schema)}.${SchemaUtils.quoteIdent(table)}`;
};

const normalizeDateValue = (value: unknown): string | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = new Date(String(value));
  if (Number.isNaN(parsed.getTime())) {
    return null;
  }
  return parsed.toISOString().slice(0, 10);
};

const normalizeTimestampValue = (value: unknown): Date | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = new Date(String(value));
  if (Number.isNaN(parsed.getTime())) {
    return null;
  }
  return parsed;
};

const prepareDbValue = (value: unknown, column?: ColumnMetadata): unknown => {
  if (value === undefined) {
    return undefined;
  }
  if (value === null) {
    return null;
  }

  if (column && JSON_TYPES.has(column.dataType)) {
    if (typeof value === "string") {
      const trimmed = value.trim();
      if (!trimmed) {
        return null;
      }
      try {
        return JSON.stringify(JSON.parse(trimmed));
      } catch {
        return JSON.stringify(trimmed);
      }
    }
    return JSON.stringify(value);
  }

  if (column && DATE_TYPES.has(column.dataType)) {
    return normalizeDateValue(value);
  }

  if (column && TIMESTAMP_TYPES.has(column.dataType)) {
    return normalizeTimestampValue(value);
  }

  return value;
};

const getColumns = async (resource: ResourceRef): Promise<ColumnMetadata[]> => {
  return SchemaUtils.getAllowedColumns(db.query.bind(db), resource.schema, resource.table);
};

const getDefaultSort = (columns: ColumnMetadata[]): string => {
  if (columns.some((column) => column.name === "updated_at")) {
    return "updated_at";
  }
  if (columns.some((column) => column.name === "recorded_end_at")) {
    return "recorded_end_at";
  }
  if (columns.some((column) => column.name === "recorded_at")) {
    return "recorded_at";
  }
  return columns[0]?.name || "id";
};

const ensureWritable = (table: string): void => {
  if (READ_ONLY_RESOURCES.has(table)) {
    const error = new Error("Resource is read-only");
    (error as any).status = 405;
    throw error;
  }
};

router.get("/", (_req, res) => {
  const schema = SchemaUtils.getSchemaName();
  res.json({
    schema,
    resources: SchemaUtils.getAllowedTables().map((table) => ({
      name: table,
      legacyName: `${schema}.${table}`,
      schema,
      table,
      readOnly: READ_ONLY_RESOURCES.has(table)
    }))
  });
});

router.get("/:resource/columns", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    const columns = await getColumns(resource);
    res.json({
      resource: resource.table,
      schema: resource.schema,
      table: resource.table,
      readOnly: READ_ONLY_RESOURCES.has(resource.table),
      columns
    });
  } catch (error) {
    next(error);
  }
});

router.get("/:resource", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    const columns = await getColumns(resource);
    const columnMap = new Map(columns.map((column) => [column.name, column]));
    const pagination = parsePagination(req.query as Record<string, unknown>, {
      defaultSort: getDefaultSort(columns),
      defaultOrder: "DESC"
    });
    const sortColumn = columnMap.has(pagination.sort)
      ? pagination.sort
      : getDefaultSort(columns);
    const where = buildAdminWhereClause(
      parseAdminFilters(req.query as Record<string, unknown>),
      columns
    );
    const tableSql = quoteResource(resource);

    const rows = await db.query(
      `SELECT * FROM ${tableSql}
       ${where.sql}
       ORDER BY ${SchemaUtils.quoteIdent(sortColumn)} ${pagination.order}
       LIMIT $${where.values.length + 1} OFFSET $${where.values.length + 2}`,
      [...where.values, pagination.perPage, pagination.offset]
    );
    const countRows = await db.query<{ count: number }>(
      `SELECT COUNT(*)::int AS count FROM ${tableSql} ${where.sql}`,
      where.values
    );
    const total = Number(countRows[0]?.count || 0);

    res.set("X-Total-Count", String(total));
    res.set("Content-Range", getContentRange(resource.table, total, pagination));
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get("/:resource/:id", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    const tableSql = quoteResource(resource);
    const rows = await db.query(
      `SELECT * FROM ${tableSql} WHERE "id" = $1 LIMIT 1`,
      [req.params.id]
    );

    if (!rows[0]) {
      res.status(404).json({ message: "Not found" });
      return;
    }

    res.json(rows[0]);
  } catch (error) {
    next(error);
  }
});

router.post("/:resource", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    ensureWritable(resource.table);
    const columns = await getColumns(resource);
    const columnMap = new Map(columns.map((column) => [column.name, column]));
    const entries = Object.entries(req.body || {}).filter(([key]) => {
      return key !== "id" && columnMap.has(key);
    });

    if (entries.length === 0) {
      res.status(400).json({ message: "No valid fields" });
      return;
    }

    const names = entries.map(([key]) => SchemaUtils.quoteIdent(key));
    const placeholders = entries.map((_, index) => `$${index + 1}`);
    const values = entries.map(([key, value]) => prepareDbValue(value, columnMap.get(key)));
    const rows = await db.query(
      `INSERT INTO ${quoteResource(resource)} (${names.join(", ")})
       VALUES (${placeholders.join(", ")})
       RETURNING *`,
      values
    );

    res.status(201).json(rows[0]);
  } catch (error) {
    next(error);
  }
});

const updateResource = async (req: Request, res: Response, next: NextFunction): Promise<void> => {
  try {
    const resource = parseResourceRef(req.params.resource);
    ensureWritable(resource.table);
    const columns = await getColumns(resource);
    const columnMap = new Map(columns.map((column) => [column.name, column]));
    const entries = Object.entries(req.body || {}).filter(([key]) => {
      return key !== "id" && columnMap.has(key);
    });

    if (entries.length === 0) {
      res.status(400).json({ message: "No valid fields" });
      return;
    }

    const sets = entries.map(([key], index) => `${SchemaUtils.quoteIdent(key)} = $${index + 1}`);
    const values = entries.map(([key, value]) => prepareDbValue(value, columnMap.get(key)));
    values.push(req.params.id);

    const rows = await db.query(
      `UPDATE ${quoteResource(resource)}
       SET ${sets.join(", ")}
       WHERE "id" = $${values.length}
       RETURNING *`,
      values
    );

    if (!rows[0]) {
      res.status(404).json({ message: "Not found" });
      return;
    }

    res.json(rows[0]);
  } catch (error) {
    next(error);
  }
};

router.patch("/:resource/:id", updateResource);
router.put("/:resource/:id", updateResource);

router.delete("/:resource/:id", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    ensureWritable(resource.table);
    const rows = await db.query<{ id: string }>(
      `DELETE FROM ${quoteResource(resource)} WHERE "id" = $1 RETURNING "id"`,
      [req.params.id]
    );

    if (!rows[0]) {
      res.status(404).json({ message: "Not found" });
      return;
    }

    res.json({ data: { id: rows[0].id } });
  } catch (error) {
    next(error);
  }
});

router.delete("/:resource", async (req, res, next) => {
  try {
    const resource = parseResourceRef(req.params.resource);
    ensureWritable(resource.table);
    const ids = req.body?.ids;

    if (!Array.isArray(ids) || ids.length === 0) {
      res.status(400).json({ message: "No ids provided" });
      return;
    }

    const rows = await db.query<{ id: string }>(
      `DELETE FROM ${quoteResource(resource)} WHERE "id" = ANY($1::text[]) RETURNING "id"`,
      [ids]
    );

    res.json({ data: rows.map((row) => row.id) });
  } catch (error) {
    next(error);
  }
});

export default router;
