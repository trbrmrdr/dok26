import { fetchUtils } from "react-admin";
import { getAdminBasicToken } from "../authProvider";

const resolveApiBaseUrl = (path: "admin" | "admin-api"): string => {
  const envUrl = import.meta.env.VITE_ADMIN_API_URL;
  if (path === "admin-api" && envUrl && envUrl.trim().length > 0) {
    const trimmedUrl = envUrl.trim().replace(/\/+$/, "");
    return trimmedUrl.endsWith("/admin") ? `${trimmedUrl}-api` : trimmedUrl;
  }

  if (typeof window === "undefined") {
    return `http://localhost:4100/${path}`;
  }

  const { protocol, hostname } = window.location;

  if (hostname === "admin.dok26.z4m.online") {
    return `https://api.dok26.z4m.online/${path}`;
  }

  if (hostname === "localhost" || hostname === "127.0.0.1") {
    return `${protocol}//${hostname}:4100/${path}`;
  }

  if (hostname.startsWith("admin.")) {
    return `${protocol}//${hostname.replace(/^admin\./, "api.")}/${path}`;
  }

  return `${protocol}//${hostname}/${path}`;
};

export const adminApiUrl = resolveApiBaseUrl("admin-api");
export const legacyAdminApiUrl = resolveApiBaseUrl("admin");

export const parseResource = (resource: string): [string, string] => {
  const [schema, table] = resource.includes(".")
    ? resource.split(".")
    : ["dok26", resource];
  return [schema, table];
};

export const getResourcePath = (resource: string): string => {
  const [, table] = parseResource(resource);
  if (table === "only_devices") {
    return "devices";
  }
  return encodeURIComponent(table);
};

export const adminHttpClient = (url: string, options: fetchUtils.Options = {}) => {
  const headers = options.headers instanceof Headers
    ? options.headers
    : new Headers(options.headers || { Accept: "application/json" });

  headers.set("Accept", "application/json");

  const token = getAdminBasicToken();
  if (token) {
    headers.set("Authorization", `Basic ${token}`);
  }

  return fetchUtils.fetchJson(url, { ...options, headers });
};
