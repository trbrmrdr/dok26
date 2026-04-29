export type SortOrder = "ASC" | "DESC";

export interface PaginationOptions {
  defaultSort?: string;
  defaultOrder?: SortOrder;
  maxPerPage?: number;
}

export interface PaginationQuery {
  page: number;
  perPage: number;
  offset: number;
  sort: string;
  order: SortOrder;
}

const firstValue = (value: unknown): string | undefined => {
  if (Array.isArray(value)) {
    return firstValue(value[0]);
  }
  if (value == null) {
    return undefined;
  }
  return String(value);
};

const parsePositiveInt = (value: unknown, fallback: number): number => {
  const parsed = Number.parseInt(firstValue(value) || "", 10);
  if (!Number.isFinite(parsed) || parsed < 1) {
    return fallback;
  }
  return parsed;
};

export const parseSortOrder = (value: unknown, fallback: SortOrder = "ASC"): SortOrder => {
  const normalized = firstValue(value)?.toUpperCase();
  if (normalized === "DESC") {
    return "DESC";
  }
  if (normalized === "ASC") {
    return "ASC";
  }
  return fallback;
};

export const parsePagination = (
  query: Record<string, unknown>,
  options: PaginationOptions = {}
): PaginationQuery => {
  const maxPerPage = options.maxPerPage || 100;
  const page = parsePositiveInt(query.page ?? query._page, 1);
  const requestedPerPage = parsePositiveInt(query.perPage ?? query._limit, 25);
  const perPage = Math.min(requestedPerPage, maxPerPage);
  const sort = firstValue(query.sort ?? query._sort) || options.defaultSort || "id";
  const order = parseSortOrder(query.order ?? query._order, options.defaultOrder || "ASC");

  return {
    page,
    perPage,
    offset: (page - 1) * perPage,
    sort,
    order
  };
};

export const getContentRange = (
  resource: string,
  total: number,
  pagination: Pick<PaginationQuery, "offset" | "perPage">
): string => {
  const start = pagination.offset;
  const end = total > 0 ? Math.min(start + pagination.perPage - 1, total - 1) : start;
  return `${resource} ${start}-${end}/${total}`;
};
