import SchemaUtils, { ColumnMetadata } from "../database/schemaUtils";

export interface WhereClause {
  sql: string;
  values: unknown[];
}

const EXACT_FILTERS = new Set([
  "device_id",
  "owner_user_id",
  "device_kind",
  "platform",
  "status",
  "max_level",
  "sync_scope"
]);
const GLOBAL_SEARCH_FILTERS = new Set(["q", "search"]);
const JSON_TYPES = new Set(["json", "jsonb"]);

const DATE_SUFFIXES = [
  { suffix: "_from", operator: ">=" },
  { suffix: "_to", operator: "<=" }
] as const;

const firstValue = (value: unknown): unknown => {
  if (Array.isArray(value)) {
    return firstValue(value[0]);
  }
  return value;
};

const isBlank = (value: unknown): boolean => {
  const normalized = firstValue(value);
  return normalized == null || String(normalized).trim() === "";
};

const normalizeValue = (value: unknown): string => String(firstValue(value)).trim();

const isDateLikeColumn = (column?: ColumnMetadata): boolean => {
  return Boolean(column && (column.dataType === "date" || column.dataType.includes("timestamp")));
};

const pushDateFilter = (
  where: string[],
  values: unknown[],
  column: ColumnMetadata,
  operator: string,
  rawValue: unknown
): void => {
  const parsed = new Date(normalizeValue(rawValue));
  if (Number.isNaN(parsed.getTime())) {
    return;
  }
  values.push(parsed);
  where.push(`${SchemaUtils.quoteIdent(column.name)} ${operator} $${values.length}`);
};

export const parseAdminFilters = (query: Record<string, unknown>): Record<string, unknown> => {
  const filters: Record<string, unknown> = {};

  const nestedFilter = query.filter;
  if (nestedFilter && typeof nestedFilter === "object" && !Array.isArray(nestedFilter)) {
    Object.assign(filters, nestedFilter as Record<string, unknown>);
  } else if (typeof nestedFilter === "string") {
    try {
      const parsed = JSON.parse(nestedFilter);
      if (parsed && typeof parsed === "object" && !Array.isArray(parsed)) {
        Object.assign(filters, parsed as Record<string, unknown>);
      }
    } catch {
      // Ignore malformed JSON filter payloads. Explicit filter[field] keys are still handled below.
    }
  }

  for (const [key, value] of Object.entries(query)) {
    const bracketMatch = key.match(/^filter\[([^\]]+)\]$/);
    if (bracketMatch) {
      filters[bracketMatch[1]] = value;
    }
  }

  return filters;
};

export const buildAdminWhereClause = (
  filters: Record<string, unknown>,
  columns: ColumnMetadata[],
  forcedFilters: Record<string, unknown> = {}
): WhereClause => {
  const columnMap = new Map(columns.map((column) => [column.name, column]));
  const where: string[] = [];
  const values: unknown[] = [];
  const mergedFilters = { ...filters, ...forcedFilters };
  const globalSearch = firstValue(mergedFilters.q ?? mergedFilters.search);

  if (!isBlank(globalSearch)) {
    const searchableColumns = columns.filter((column) => !JSON_TYPES.has(column.dataType));
    if (searchableColumns.length > 0) {
      values.push(`%${normalizeValue(globalSearch)}%`);
      const placeholder = `$${values.length}`;
      where.push(
        `(${searchableColumns
          .map((column) => `${SchemaUtils.quoteIdent(column.name)}::text ILIKE ${placeholder}`)
          .join(" OR ")})`
      );
    }
  }

  for (const [key, rawValue] of Object.entries(mergedFilters)) {
    if (GLOBAL_SEARCH_FILTERS.has(key)) {
      continue;
    }

    if (isBlank(rawValue)) {
      continue;
    }

    const directColumn = columnMap.get(key);
    if (directColumn) {
      values.push(normalizeValue(rawValue));
      if (EXACT_FILTERS.has(key)) {
        where.push(`${SchemaUtils.quoteIdent(key)} = $${values.length}`);
      } else if (isDateLikeColumn(directColumn)) {
        where.push(`${SchemaUtils.quoteIdent(key)} = $${values.length}`);
      } else {
        where.push(`${SchemaUtils.quoteIdent(key)}::text ILIKE $${values.length}`);
        values[values.length - 1] = `%${values[values.length - 1]}%`;
      }
      continue;
    }

    for (const { suffix, operator } of DATE_SUFFIXES) {
      if (!key.endsWith(suffix)) {
        continue;
      }

      const baseField = key.slice(0, -suffix.length);
      const baseColumn = columnMap.get(baseField);
      if (isDateLikeColumn(baseColumn)) {
        pushDateFilter(where, values, baseColumn!, operator, rawValue);
      }
      break;
    }
  }

  return {
    sql: where.length ? `WHERE ${where.join(" AND ")}` : "",
    values
  };
};
