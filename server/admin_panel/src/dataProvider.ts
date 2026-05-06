import { DataProvider } from "react-admin";
import { adminApiUrl, adminHttpClient, getResourcePath } from "./utils/adminApi";

const mapRecord = <T extends Record<string, unknown>>(record: T): T & { id: string } => {
  if ("id" in record && record.id != null) {
    return record as T & { id: string };
  }

  const fallbackKey =
    (record.user_id as string | undefined) ||
    (record.device_id as string | undefined) ||
    (record.alert_id as string | undefined);

  if (fallbackKey) {
    return { ...record, id: fallbackKey };
  }

  const [firstKey] = Object.keys(record);
  return { ...record, id: String(record[firstKey]) };
};

const getTotal = (headers: Headers, dataLength: number): number => {
  const totalCount = headers.get("X-Total-Count");
  if (totalCount) {
    return Number(totalCount);
  }

  const contentRange = headers.get("Content-Range");
  if (contentRange?.includes("/")) {
    return Number(contentRange.split("/")[1]);
  }

  return dataLength;
};

const appendFilters = (query: URLSearchParams, filter: Record<string, unknown> = {}) => {
  Object.entries(filter).forEach(([key, value]) => {
    if (value == null || value === "") {
      return;
    }
    query.set(`filter[${key}]`, value instanceof Date ? value.toISOString() : String(value));
  });
};

const buildListQuery = (params: any): URLSearchParams => {
  const query = new URLSearchParams({
    page: String(params.pagination.page),
    perPage: String(params.pagination.perPage),
    sort: params.sort.field,
    order: params.sort.order
  });
  appendFilters(query, params.filter || {});
  return query;
};

export const dataProvider = {
  getList: async (resource: string, params: any) => {
    const query = buildListQuery(params);
    const url = resource === "only_devices"
      ? `${adminApiUrl}/devices/only-devices?${query.toString()}`
      : `${adminApiUrl}/resources/${getResourcePath(resource)}?${query.toString()}`;

    const { json, headers } = await adminHttpClient(url);

    return {
      data: (json as Record<string, unknown>[]).map(mapRecord),
      total: getTotal(headers, (json as unknown[]).length)
    };
  },

  getOne: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}/${params.id}`);
    return { data: mapRecord(json as Record<string, unknown>) };
  },

  getMany: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const settled = await Promise.allSettled(
      params.ids.map(async (id: string | number) => {
        const { json } = await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}/${id}`);
        return mapRecord(json as Record<string, unknown>);
      })
    );

    return {
      data: settled
        .filter((item): item is PromiseFulfilledResult<Record<string, unknown> & { id: string }> => item.status === "fulfilled")
        .map((item) => item.value)
    };
  },

  getManyReference: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const query = buildListQuery({
      ...params,
      filter: { ...(params.filter || {}), [params.target]: params.id }
    });

    const { json, headers } = await adminHttpClient(
      `${adminApiUrl}/resources/${resourcePath}?${query.toString()}`
    );

    return {
      data: (json as Record<string, unknown>[]).map(mapRecord),
      total: getTotal(headers, (json as unknown[]).length)
    };
  },

  update: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}/${params.id}`, {
      method: "PATCH",
      body: JSON.stringify(params.data)
    });
    return { data: mapRecord(json as Record<string, unknown>) };
  },

  updateMany: async (resource: string, params: any) => {
    const updates = await Promise.all(
      params.ids.map(async (id: string | number) => {
        const result = await dataProvider.update(resource, {
          id,
          data: params.data,
          previousData: {}
        });
        return result.data.id;
      })
    );
    return { data: updates };
  },

  create: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}`, {
      method: "POST",
      body: JSON.stringify(params.data)
    });
    return { data: mapRecord(json as Record<string, unknown>) };
  },

  delete: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}/${params.id}`, {
      method: "DELETE"
    });
    return { data: { id: params.id } };
  },

  deleteMany: async (resource: string, params: any) => {
    const resourcePath = getResourcePath(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/resources/${resourcePath}`, {
      method: "DELETE",
      body: JSON.stringify({ ids: params.ids })
    });
    return { data: (json as { data: string[] }).data };
  }
} as unknown as DataProvider;
