import crypto from "crypto";
import { cleanText, JsonObject } from "./json";

export const hashText = (value: string): string => {
  return crypto.createHash("sha256").update(value).digest("hex");
};

export const keyPrefix = (value: string): string => {
  return value.length <= 8 ? value : value.slice(0, 8);
};

const canonicalKeyPart = (value: unknown): string => {
  return (cleanText(value) ?? "unknown").toLowerCase();
};

export const deriveStableDeviceKey = (payload: JsonObject): string | null => {
  const provided = cleanText(payload.stableDeviceKey ?? payload.stable_device_key);
  if (provided) {
    return provided;
  }

  const installSeed =
    cleanText(payload.appInstallId ?? payload.app_install_id) ??
    cleanText(payload.clientDeviceId ?? payload.client_device_id) ??
    cleanText(payload.androidId ?? payload.android_id) ??
    cleanText(payload.iosVendorId ?? payload.ios_vendor_id);

  if (!installSeed) {
    return null;
  }

  const fingerprint = [
    "watch_guard_device_v1",
    canonicalKeyPart(payload.platform),
    canonicalKeyPart(payload.packageName ?? payload.package_name),
    canonicalKeyPart(payload.vendor),
    canonicalKeyPart(payload.model),
    installSeed
  ].join("|");

  return `wgdev_${hashText(fingerprint).slice(0, 32)}`;
};

export const chunkKeyFor = (deviceId: string, scope: string, items: JsonObject[]): string => {
  const first = cleanText(items[0]?.t) ?? cleanText(items[0]?.time) ?? "start";
  const last = cleanText(items[items.length - 1]?.t) ?? cleanText(items[items.length - 1]?.time) ?? "end";
  return hashText(`${deviceId}:${scope}:${first}:${last}:${items.length}`).slice(0, 24);
};

export const snapshotKeyFor = (deviceId: string, recordedAt: string): string => {
  return hashText(`${deviceId}:snapshot:${recordedAt}`).slice(0, 24);
};
