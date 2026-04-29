export interface ColumnMetadata {
  name: string;
  dataType: string;
  udtName: string;
}

const SCHEMA_NAME = "dok26";

const ALLOWED_TABLES = [
  "users",
  "devices",
  "device_keys",
  "sync_cursors",
  "location_chunks",
  "health_chunks",
  "device_snapshots",
  "runtime_log_chunks",
  "device_map_latest",
  "device_diagnostics_latest"
] as const;

const columnsCache = new Map<string, ColumnMetadata[]>();

export class SchemaUtils {
  static getSchemaName(): string {
    return SCHEMA_NAME;
  }

  static getAllowedTables(): string[] {
    return [...ALLOWED_TABLES];
  }

  static getRequiredRelations(): string[] {
    return ALLOWED_TABLES.map((table) => `${SCHEMA_NAME}.${table}`);
  }

  static getSetSchemaSQL(): string {
    return `SET search_path TO ${SCHEMA_NAME}, public`;
  }

  static getCreateSchemaSQL(): string {
    return `CREATE SCHEMA IF NOT EXISTS ${SCHEMA_NAME}`;
  }

  static isAllowed(schema: string, table: string): boolean {
    return schema === SCHEMA_NAME && ALLOWED_TABLES.includes(table as (typeof ALLOWED_TABLES)[number]);
  }

  static quoteIdent(value: string): string {
    return `"${value.replace(/"/g, "\"\"")}"`;
  }

  static sanitizeOrder(value: unknown): "ASC" | "DESC" {
    return value === "DESC" || value === "desc" ? "DESC" : "ASC";
  }

  static async getAllowedColumns(
    query: (sql: string, params?: unknown[]) => Promise<unknown[]>,
    schema: string,
    table: string
  ): Promise<ColumnMetadata[]> {
    const cacheKey = `${schema}.${table}`;
    if (columnsCache.has(cacheKey)) {
      return columnsCache.get(cacheKey)!;
    }

    const rows = await query(
      `SELECT column_name, data_type, udt_name
       FROM information_schema.columns
       WHERE table_schema = $1 AND table_name = $2
       ORDER BY ordinal_position`,
      [schema, table]
    );

    const mapped = rows.map((row: any) => ({
      name: row.column_name,
      dataType: row.data_type,
      udtName: row.udt_name
    }));

    columnsCache.set(cacheKey, mapped);
    return mapped;
  }
}

export default SchemaUtils;
