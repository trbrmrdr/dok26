import { fetchUtils } from "react-admin";
import { getAdminBasicToken } from "../authProvider";

const resolveAdminApiUrl = (): string => {
  const envUrl = import.meta.env.VITE_ADMIN_API_URL;
  if (envUrl && envUrl.trim().length > 0) {
    return envUrl;
  }

  if (typeof window === "undefined") {
    return "http://localhost:4100/admin";
  }

  const { protocol, hostname } = window.location;

  if (hostname === "admin.dok26.z4m.online") {
    return "https://api.dok26.z4m.online/admin";
  }

  if (hostname === "localhost" || hostname === "127.0.0.1") {
    return `${protocol}//${hostname}:4100/admin`;
  }

  if (hostname.startsWith("admin.")) {
    return `${protocol}//${hostname.replace(/^admin\./, "api.")}/admin`;
  }

  return `${protocol}//${hostname}/admin`;
};

export const adminApiUrl = resolveAdminApiUrl();

export const parseResource = (resource: string): [string, string] => {
  const [schema, table] = resource.includes(".")
    ? resource.split(".")
    : ["dok26", resource];
  return [schema, table];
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
