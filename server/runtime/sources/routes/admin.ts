import { Router } from "express";
import db from "../database/connection";
import SchemaUtils, { ColumnMetadata } from "../database/schemaUtils";

const router = Router();

const DATE_TYPES = new Set(["date"]);
const TIMESTAMP_TYPES = new Set(["timestamp without time zone", "timestamp with time zone"]);
const JSON_TYPES = new Set(["json", "jsonb"]);
const READ_ONLY_RESOURCES = new Set(["device_map_latest", "device_diagnostics_latest"]);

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

const ensureAllowed = (schema: string, table: string): void => {
  if (!SchemaUtils.isAllowed(schema, table)) {
    const error = new Error("Forbidden");
    (error as any).status = 403;
    throw error;
  }
};

const ensureWritable = (table: string): void => {
  if (READ_ONLY_RESOURCES.has(table)) {
    const error = new Error("Resource is read-only");
    (error as any).status = 405;
    throw error;
  }
};

router.get("/", (_req, res) => {
  res.json({
    ok: true,
    schema: SchemaUtils.getSchemaName(),
    tables: SchemaUtils.getAllowedTables()
  });
});

router.get("/_meta/resources", (_req, res) => {
  const schema = SchemaUtils.getSchemaName();
  res.json({
    schema,
    resources: SchemaUtils.getAllowedTables().map((table) => ({
      name: `${schema}.${table}`,
      schema,
      table,
      readOnly: READ_ONLY_RESOURCES.has(table)
    }))
  });
});

router.get("/:schema/:table", async (req, res, next) => {
  try {
    const { schema, table } = req.params;
    ensureAllowed(schema, table);

    const {
      _page = "1",
      _limit = "25",
      _sort = "id",
      _order = "ASC",
      ...filters
    } = req.query as Record<string, string>;

    const columns = await SchemaUtils.getAllowedColumns(db.query.bind(db), schema, table);
    const columnMap = new Map(columns.map((column) => [column.name, column]));
    const offset = (Number(_page) - 1) * Number(_limit);
    const where: string[] = [];
    const values: unknown[] = [];

    for (const [key, rawValue] of Object.entries(filters)) {
      const column = columnMap.get(key);
      if (!column || rawValue == null || String(rawValue).trim() === "") {
        continue;
      }
      values.push(`%${String(rawValue).trim()}%`);
      where.push(`${SchemaUtils.quoteIdent(column.name)}::text ILIKE $${values.length}`);
    }

    const defaultSort = columnMap.has("id") ? "id" : columns[0]?.name || "id";
    const sortField = columnMap.has(_sort) ? _sort : defaultSort;
    const order = SchemaUtils.sanitizeOrder(_order);
    const whereSql = where.length ? `WHERE ${where.join(" AND ")}` : "";
    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const sortSql = SchemaUtils.quoteIdent(sortField);

    const rows = await db.query(
      `SELECT * FROM ${schemaSql}.${tableSql}
       ${whereSql}
       ORDER BY ${sortSql} ${order}
       LIMIT ${Number(_limit)} OFFSET ${offset}`,
      values
    );

    const countRows = await db.query<{ count: number }>(
      `SELECT COUNT(*)::int AS count FROM ${schemaSql}.${tableSql} ${whereSql}`,
      values
    );

    const total = Number(countRows[0]?.count || 0);
    const start = offset;
    const end = rows.length > 0 ? offset + rows.length - 1 : offset;
    res.set("X-Total-Count", String(total));
    res.set("Content-Range", `${table} ${start}-${end}/${total}`);
    res.json(rows);
  } catch (error) {
    next(error);
  }
});

router.get("/:schema/:table/columns", async (req, res, next) => {
  try {
    const { schema, table } = req.params;
    ensureAllowed(schema, table);
    const columns = await SchemaUtils.getAllowedColumns(db.query.bind(db), schema, table);
    res.json({ columns, readOnly: READ_ONLY_RESOURCES.has(table) });
  } catch (error) {
    next(error);
  }
});

router.get("/:schema/:table/:id", async (req, res, next) => {
  try {
    const { schema, table, id } = req.params;
    ensureAllowed(schema, table);

    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const rows = await db.query(
      `SELECT * FROM ${schemaSql}.${tableSql} WHERE "id" = $1 LIMIT 1`,
      [id]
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

router.post("/:schema/:table", async (req, res, next) => {
  try {
    const { schema, table } = req.params;
    ensureAllowed(schema, table);
    ensureWritable(table);
    const columns = await SchemaUtils.getAllowedColumns(db.query.bind(db), schema, table);
    const columnMap = new Map(columns.map((column) => [column.name, column]));

    const entries = Object.entries(req.body || {}).filter(([key]) => key !== "id" && columnMap.has(key));
    if (entries.length === 0) {
      res.status(400).json({ message: "No valid fields" });
      return;
    }

    const names = entries.map(([key]) => SchemaUtils.quoteIdent(key));
    const placeholders = entries.map((_, index) => `$${index + 1}`);
    const values = entries.map(([key, value]) => prepareDbValue(value, columnMap.get(key)));

    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const rows = await db.query(
      `INSERT INTO ${schemaSql}.${tableSql} (${names.join(", ")})
       VALUES (${placeholders.join(", ")})
       RETURNING *`,
      values
    );

    res.status(201).json(rows[0]);
  } catch (error) {
    next(error);
  }
});

router.put("/:schema/:table/:id", async (req, res, next) => {
  try {
    const { schema, table, id } = req.params;
    ensureAllowed(schema, table);
    ensureWritable(table);
    const columns = await SchemaUtils.getAllowedColumns(db.query.bind(db), schema, table);
    const columnMap = new Map(columns.map((column) => [column.name, column]));

    const entries = Object.entries(req.body || {}).filter(([key]) => key !== "id" && columnMap.has(key));
    if (entries.length === 0) {
      res.status(400).json({ message: "No valid fields" });
      return;
    }

    const sets = entries.map(([key], index) => `${SchemaUtils.quoteIdent(key)} = $${index + 1}`);
    const values = entries.map(([key, value]) => prepareDbValue(value, columnMap.get(key)));
    values.push(id);

    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const rows = await db.query(
      `UPDATE ${schemaSql}.${tableSql}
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
});

router.delete("/:schema/:table/:id", async (req, res, next) => {
  try {
    const { schema, table, id } = req.params;
    ensureAllowed(schema, table);
    ensureWritable(table);

    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const rows = await db.query(
      `DELETE FROM ${schemaSql}.${tableSql} WHERE "id" = $1 RETURNING "id"`,
      [id]
    );

    if (!rows[0]) {
      res.status(404).json({ message: "Not found" });
      return;
    }

    res.json({ data: { id } });
  } catch (error) {
    next(error);
  }
});

router.delete("/:schema/:table", async (req, res, next) => {
  try {
    const { schema, table } = req.params;
    ensureAllowed(schema, table);
    ensureWritable(table);
    const ids = req.body?.ids;

    if (!Array.isArray(ids) || ids.length === 0) {
      res.status(400).json({ message: "No ids provided" });
      return;
    }

    const schemaSql = SchemaUtils.quoteIdent(schema);
    const tableSql = SchemaUtils.quoteIdent(table);
    const rows = await db.query<{ id: string }>(
      `DELETE FROM ${schemaSql}.${tableSql} WHERE "id" = ANY($1::text[]) RETURNING "id"`,
      [ids]
    );

    res.json({ data: rows.map((row) => row.id) });
  } catch (error) {
    next(error);
  }
});

export default router;
