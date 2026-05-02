import type { AdminRecord, DeviceFilters, DeviceScopeMode } from "./types";

export const formatDateTime = (value: unknown): string => {
  if (!value) {
    return "-";
  }
  const parsed = new Date(String(value));
  if (Number.isNaN(parsed.getTime())) {
    return String(value);
  }
  return parsed.toLocaleString();
};

export const formatValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "-";
  }
  if (typeof value === "object") {
    return JSON.stringify(value);
  }
  return String(value);
};

export const buildDeviceDataQuery = (
  scope: DeviceScopeMode,
  filters: DeviceFilters
): string => {
  const query = new URLSearchParams({ scope });
  if (filters.sourceDeviceId.trim()) {
    query.set("sourceDeviceId", filters.sourceDeviceId.trim());
  }
  if (filters.appVersion.trim()) {
    query.set("appVersion", filters.appVersion.trim());
  }
  if (filters.packageName.trim()) {
    query.set("packageName", filters.packageName.trim());
  }
  if (filters.status.trim()) {
    query.set("status", filters.status.trim());
  }
  return query.toString();
};

export const uniqueDeviceValues = (devices: AdminRecord[], key: string): string[] => {
  return Array.from(
    new Set(
      devices
        .map((device) => String(device[key] || "").trim())
        .filter(Boolean)
    )
  ).sort((left, right) => left.localeCompare(right));
};

export const deviceRecordLabel = (device: AdminRecord): string => {
  return [
    device.label || device.id,
    device.app_version || "no app",
    device.package_name || "no package",
    device.status || "no status"
  ].join(" · ");
};
