import { DataProvider } from "react-admin";
import { adminApiUrl, adminHttpClient, parseResource } from "./utils/adminApi";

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

export const dataProvider = {
  getList: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    const query = new URLSearchParams({
      _page: String(params.pagination.page),
      _limit: String(params.pagination.perPage),
      _sort: params.sort.field,
      _order: params.sort.order,
      ...Object.fromEntries(
        Object.entries(params.filter || {}).map(([key, value]) => [key, String(value)])
      )
    });

    const { json, headers } = await adminHttpClient(
      `${adminApiUrl}/${schema}/${table}?${query.toString()}`
    );

    return {
      data: (json as Record<string, unknown>[]).map(mapRecord),
      total: getTotal(headers, (json as unknown[]).length)
    };
  },

  getOne: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/${schema}/${table}/${params.id}`);
    return { data: mapRecord(json as Record<string, unknown>) };
  },

  getMany: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    const settled = await Promise.allSettled(
      params.ids.map(async (id: string | number) => {
        const { json } = await adminHttpClient(`${adminApiUrl}/${schema}/${table}/${id}`);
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
    const [schema, table] = parseResource(resource);
    const query = new URLSearchParams({
      _page: String(params.pagination.page),
      _limit: String(params.pagination.perPage),
      _sort: params.sort.field,
      _order: params.sort.order,
      [params.target]: String(params.id),
      ...Object.fromEntries(
        Object.entries(params.filter || {}).map(([key, value]) => [key, String(value)])
      )
    });

    const { json, headers } = await adminHttpClient(
      `${adminApiUrl}/${schema}/${table}?${query.toString()}`
    );

    return {
      data: (json as Record<string, unknown>[]).map(mapRecord),
      total: getTotal(headers, (json as unknown[]).length)
    };
  },

  update: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/${schema}/${table}/${params.id}`, {
      method: "PUT",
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
    const [schema, table] = parseResource(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/${schema}/${table}`, {
      method: "POST",
      body: JSON.stringify(params.data)
    });
    return { data: mapRecord(json as Record<string, unknown>) };
  },

  delete: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    await adminHttpClient(`${adminApiUrl}/${schema}/${table}/${params.id}`, {
      method: "DELETE"
    });
    return { data: { id: params.id } };
  },

  deleteMany: async (resource: string, params: any) => {
    const [schema, table] = parseResource(resource);
    const { json } = await adminHttpClient(`${adminApiUrl}/${schema}/${table}`, {
      method: "DELETE",
      body: JSON.stringify({ ids: params.ids })
    });
    return { data: (json as { data: string[] }).data };
  }
} as unknown as DataProvider;
