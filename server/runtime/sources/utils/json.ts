export type JsonObject = Record<string, unknown>;

export const isObject = (value: unknown): value is JsonObject => {
  return typeof value === "object" && value !== null && !Array.isArray(value);
};

export const asObject = (value: unknown): JsonObject => {
  return isObject(value) ? value : {};
};

export const asArray = (value: unknown): unknown[] => {
  return Array.isArray(value) ? value : [];
};

export const cleanText = (value: unknown): string | null => {
  if (typeof value !== "string") {
    return null;
  }
  const trimmed = value.trim();
  return trimmed.length > 0 ? trimmed : null;
};

export const textOr = (value: unknown, fallback: string): string => {
  return cleanText(value) ?? fallback;
};

export const numberOrNull = (value: unknown): number | null => {
  if (typeof value === "number" && Number.isFinite(value)) {
    return value;
  }
  if (typeof value === "string" && value.trim()) {
    const parsed = Number(value);
    return Number.isFinite(parsed) ? parsed : null;
  }
  return null;
};

export const compactUndefined = (value: JsonObject): JsonObject => {
  return Object.fromEntries(Object.entries(value).filter(([, item]) => item !== undefined && item !== null));
};

export const jsonbParam = (value: unknown): string => {
  return JSON.stringify(value ?? null);
};

export const clampDeviceKind = (value: unknown): string => {
  const normalized = cleanText(value) ?? "phone";
  return ["phone", "watch", "health_layer", "vendor_bridge", "unknown"].includes(normalized)
    ? normalized
    : "unknown";
};

export const clampPlatform = (value: unknown): string => {
  const normalized = cleanText(value) ?? "unknown";
  return ["android", "ios", "web", "server", "unknown"].includes(normalized)
    ? normalized
    : "unknown";
};
