import { asObject, cleanText, JsonObject, numberOrNull } from "../utils/json";

export type MobileRuntimePolicy = JsonObject;

const DEFAULT_MOBILE_RUNTIME_POLICY: MobileRuntimePolicy = {
  schemaVersion: 1,
  revision: "server-default-v1",
  source: "server_default",
  latestSyncSeconds: 60,
  gpsIntervalSeconds: 60,
  gpsAccuracyTargetM: 150,
  gpsRetryPoorAccuracySeconds: 30,
  gpsMinDistanceM: 50,
  uploadEnabled: true,
  uploadIntervalSeconds: 30,
  uploadMaxChunkSize: 30,
  appUpdateEnabled: true,
  appUpdateMetadataUrl: "",
  appUpdateCheckIntervalSeconds: 60,
  appUpdateAutoDownload: true,
  appUpdateAutoInstall: true,
  modules: {
    gps: true,
    healthConnect: true,
    ble: true,
    upload: true,
    appUpdate: true
  },
  notice: null
};

const clampInt = (
  value: unknown,
  fallback: number,
  min: number,
  max: number
): number => {
  const parsed = numberOrNull(value);
  if (parsed == null) {
    return fallback;
  }
  return Math.min(max, Math.max(min, Math.round(parsed)));
};

const boolOr = (value: unknown, fallback: boolean): boolean => {
  if (typeof value === "boolean") {
    return value;
  }
  if (typeof value === "string") {
    const normalized = value.trim().toLowerCase();
    if (["true", "1", "yes", "on"].includes(normalized)) {
      return true;
    }
    if (["false", "0", "no", "off"].includes(normalized)) {
      return false;
    }
  }
  return fallback;
};

const textOrNull = (value: unknown): string | null => cleanText(value);

const policySource = (
  direct: JsonObject,
  nested: JsonObject,
  key: string
): unknown => {
  return direct[key] ?? nested[key];
};

export const defaultMobileRuntimePolicy = (): MobileRuntimePolicy => {
  return {
    ...DEFAULT_MOBILE_RUNTIME_POLICY,
    modules: {
      ...asObject(DEFAULT_MOBILE_RUNTIME_POLICY.modules)
    }
  };
};

export const normalizeMobileRuntimePolicy = (
  rawPolicy: unknown,
  fallback: MobileRuntimePolicy = defaultMobileRuntimePolicy()
): MobileRuntimePolicy => {
  const direct = asObject(rawPolicy);
  const timings = asObject(direct.timings);
  const modules = asObject(direct.modules);
  const appUpdate = asObject(direct.appUpdate ?? direct.app_update);
  const notice = asObject(direct.notice);
  const fallbackModules = asObject(fallback.modules);

  const noticeHasContent =
    Boolean(cleanText(notice.id) || cleanText(notice.title) || cleanText(notice.body));
  const normalizedNotice = noticeHasContent
    ? {
        enabled: boolOr(notice.enabled, false),
        id: cleanText(notice.id) ?? cleanText(direct.revision) ?? `notice-${Date.now()}`,
        title: cleanText(notice.title) ?? "Watch Guard",
        body: cleanText(notice.body) ?? "Сервер обновил настройки приложения."
      }
    : null;

  return {
    schemaVersion: 1,
    revision: cleanText(direct.revision) ?? cleanText(fallback.revision) ?? "server-default-v1",
    updatedAt: cleanText(direct.updatedAt ?? direct.updated_at) ?? new Date().toISOString(),
    source: cleanText(direct.source) ?? "server",
    latestSyncSeconds: clampInt(
      policySource(direct, timings, "latestSyncSeconds"),
      Number(fallback.latestSyncSeconds ?? 60),
      1,
      86400
    ),
    gpsIntervalSeconds: clampInt(
      policySource(direct, timings, "gpsIntervalSeconds"),
      Number(fallback.gpsIntervalSeconds ?? 60),
      1,
      86400
    ),
    gpsAccuracyTargetM: clampInt(
      policySource(direct, timings, "gpsAccuracyTargetM"),
      Number(fallback.gpsAccuracyTargetM ?? 150),
      1,
      5000
    ),
    gpsRetryPoorAccuracySeconds: clampInt(
      policySource(direct, timings, "gpsRetryPoorAccuracySeconds"),
      Number(fallback.gpsRetryPoorAccuracySeconds ?? 30),
      1,
      86400
    ),
    gpsMinDistanceM: clampInt(
      policySource(direct, timings, "gpsMinDistanceM"),
      Number(fallback.gpsMinDistanceM ?? 50),
      0,
      10000
    ),
    uploadEnabled: boolOr(
      direct.uploadEnabled ?? modules.upload,
      Boolean(fallback.uploadEnabled ?? true)
    ),
    uploadIntervalSeconds: clampInt(
      policySource(direct, timings, "uploadIntervalSeconds"),
      Number(fallback.uploadIntervalSeconds ?? 30),
      1,
      86400
    ),
    uploadMaxChunkSize: clampInt(
      policySource(direct, timings, "uploadMaxChunkSize"),
      Number(fallback.uploadMaxChunkSize ?? 30),
      1,
      30
    ),
    appUpdateEnabled: boolOr(
      direct.appUpdateEnabled ??
        appUpdate.enabled ??
        modules.appUpdate ??
        modules.app_update,
      Boolean(fallback.appUpdateEnabled ?? true)
    ),
    appUpdateMetadataUrl:
      textOrNull(direct.appUpdateMetadataUrl ?? appUpdate.metadataUrl ?? appUpdate.metadata_url) ??
      String(fallback.appUpdateMetadataUrl ?? ""),
    appUpdateCheckIntervalSeconds: clampInt(
      direct.appUpdateCheckIntervalSeconds ?? appUpdate.checkIntervalSeconds ?? appUpdate.check_interval_seconds,
      Number(fallback.appUpdateCheckIntervalSeconds ?? 60),
      30,
      86400
    ),
    appUpdateAutoDownload: boolOr(
      direct.appUpdateAutoDownload ?? appUpdate.autoDownload ?? appUpdate.auto_download,
      Boolean(fallback.appUpdateAutoDownload ?? true)
    ),
    appUpdateAutoInstall: boolOr(
      direct.appUpdateAutoInstall ?? appUpdate.autoInstall ?? appUpdate.auto_install,
      Boolean(fallback.appUpdateAutoInstall ?? true)
    ),
    modules: {
      gps: boolOr(modules.gps, Boolean(fallbackModules.gps ?? true)),
      healthConnect: boolOr(
        modules.healthConnect ?? modules.health_connect,
        Boolean(fallbackModules.healthConnect ?? true)
      ),
      ble: boolOr(modules.ble, Boolean(fallbackModules.ble ?? true)),
      upload: boolOr(modules.upload, Boolean(fallbackModules.upload ?? true)),
      appUpdate: boolOr(
        modules.appUpdate ?? modules.app_update,
        Boolean(fallbackModules.appUpdate ?? true)
      )
    },
    notice: normalizedNotice
  };
};

export const devicePolicyFromMeta = (device: JsonObject): MobileRuntimePolicy => {
  const meta = asObject(device.meta);
  const base = defaultMobileRuntimePolicy();
  return normalizeMobileRuntimePolicy(
    meta.runtimePolicy ?? meta.mobileRuntimePolicy ?? meta.mobile_runtime_policy,
    base
  );
};
