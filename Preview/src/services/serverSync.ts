type PreviewWard = {
  id: string;
  name: string;
  relation: string;
  locationLabel: string;
  online: boolean;
  lastPulse: number;
  spo2: number;
  batteryPct: number;
  syncAge: string;
  note: string;
  permissions: Record<string, boolean>;
  alerts: Array<{
    id: string;
    title: string;
    severity: string;
    status: string;
    triggeredAt: string;
  }>;
};

type PreviewControlForm = {
  fullName: string;
  phone: string;
  watchModel: string;
  sourceType: string;
  emergencyContact: string;
  emergencyPhone: string;
  medicalNote: string;
};

type PreviewTrustForm = {
  fullName: string;
  relationType: string;
  channel: string;
  phone: string;
  email: string;
  canViewLocation: boolean;
  canReceiveAlerts: boolean;
  canCall: boolean;
};

type PreviewSettings = Record<string, boolean>;

export type PreviewSyncPayload = {
  controlForm: PreviewControlForm;
  trustForm: PreviewTrustForm;
  settings: PreviewSettings;
  wards: PreviewWard[];
  selectedWardId: string;
};

type WatchGuardConfig = {
  serverUrl?: string;
  ingestKey?: string;
  deviceKey?: string;
  stableDeviceKey?: string;
};

type RegistrationResponse = {
  device?: {
    id?: string;
    stable_device_key?: string;
    stableDeviceKey?: string;
  };
};

export type PreviewSyncResult = {
  status: "skipped" | "ok" | "failed";
  message: string;
  serverDeviceId?: string;
};

declare global {
  interface Window {
    __WATCH_GUARD_CONFIG__?: WatchGuardConfig;
  }
}

const installIdKey = "watch_guard.preview.app_install_id.v1";
const lastFingerprintKey = "watch_guard.preview.last_server_fingerprint.v1";
const serverDeviceIdKey = "watch_guard.preview.server_device_id.v1";
const serverStableKey = "watch_guard.preview.server_stable_key.v1";
const defaultServerBaseUrl = "https://api.dok26.z4m.online";

function configValue(key: keyof WatchGuardConfig, storageKey: string): string {
  const fromWindow = window.__WATCH_GUARD_CONFIG__?.[key]?.trim();
  if (fromWindow) {
    return fromWindow;
  }
  return window.localStorage.getItem(storageKey)?.trim() || "";
}

function resolveServerBaseUrl(): string {
  const configured = configValue("serverUrl", "watch_guard.preview.server_url.v1");
  if (configured) {
    return configured;
  }

  const { protocol, hostname } = window.location;
  if (hostname === "localhost" || hostname === "127.0.0.1") {
    return "http://localhost:4100";
  }
  if (hostname.startsWith("admin.")) {
    return `${protocol}//${hostname.replace(/^admin\./, "api.")}`;
  }
  if (hostname === "dok26.z4m.online" || hostname.endsWith(".dok26.z4m.online")) {
    return defaultServerBaseUrl;
  }
  return defaultServerBaseUrl;
}

function apiUrl(path: string): string {
  const cleanBase = resolveServerBaseUrl().replace(/\/+$/, "");
  const apiBase = cleanBase.endsWith("/api") ? cleanBase : `${cleanBase}/api`;
  return `${apiBase}${path}`;
}

function headers(): HeadersInit {
  const ingestKey = configValue("ingestKey", "watch_guard.preview.ingest_key.v1");
  return {
    "Content-Type": "application/json",
    ...(ingestKey ? { "X-Watch-Guard-Key": ingestKey } : {}),
  };
}

async function getJson(path: string): Promise<Record<string, unknown>> {
  const response = await window.fetch(apiUrl(path), {
    method: "GET",
    headers: headers(),
  });
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}: ${await response.text()}`);
  }
  return response.json() as Promise<Record<string, unknown>>;
}

async function postJson(
  path: string,
  body: Record<string, unknown>,
): Promise<Record<string, unknown>> {
  const response = await window.fetch(apiUrl(path), {
    method: "POST",
    headers: headers(),
    body: JSON.stringify(body),
  });
  if (!response.ok) {
    throw new Error(`HTTP ${response.status}: ${await response.text()}`);
  }
  return response.json() as Promise<Record<string, unknown>>;
}

function randomSuffix(): string {
  const bytes = new Uint8Array(12);
  if (window.crypto?.getRandomValues) {
    window.crypto.getRandomValues(bytes);
    return Array.from(bytes, (item) => {
      const part = item.toString(36);
      return part.length === 1 ? `0${part}` : part;
    }).join("");
  }
  return Math.random().toString(36).slice(2);
}

function loadOrCreateInstallId(): string {
  const existing = window.localStorage.getItem(installIdKey)?.trim();
  if (existing) {
    return existing;
  }
  const next = `web-install-${Date.now()}-${randomSuffix()}`;
  window.localStorage.setItem(installIdKey, next);
  return next;
}

function stableHash(raw: string): string {
  let hash = 2166136261;
  for (let index = 0; index < raw.length; index += 1) {
    hash ^= raw.charCodeAt(index);
    hash = Math.imul(hash, 16777619);
  }
  return (hash >>> 0).toString(36);
}

function hasMeaningfulData(payload: PreviewSyncPayload): boolean {
  return payload.wards.some((ward) => {
    return (
      ward.name.trim().length > 0 ||
      ward.lastPulse > 0 ||
      ward.spo2 > 0 ||
      ward.batteryPct > 0 ||
      ward.alerts.length > 0
    );
  });
}

function fingerprint(payload: PreviewSyncPayload): string {
  return stableHash(
    JSON.stringify({
      controlForm: payload.controlForm,
      trustForm: payload.trustForm,
      settings: payload.settings,
      wards: payload.wards,
      selectedWardId: payload.selectedWardId,
    }),
  );
}

function parseCoordinate(label: string): { lat: number; lon: number } | null {
  const match = label.match(/(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)/);
  if (!match) {
    return null;
  }
  const lat = Number(match[1]);
  const lon = Number(match[2]);
  if (!Number.isFinite(lat) || !Number.isFinite(lon)) {
    return null;
  }
  return { lat, lon };
}

async function registerDevice(
  payload: PreviewSyncPayload,
  installId: string,
): Promise<{ deviceId: string; stableDeviceKey: string }> {
  const deviceKey = configValue("deviceKey", "watch_guard.preview.device_key.v1");
  const stableOverride = configValue("stableDeviceKey", "watch_guard.preview.stable_device_key.v1");
  const registration = (await postJson("/mobile/devices/register", {
    user: {
      externalUserKey: `web:${installId}`,
      displayName: payload.controlForm.fullName.trim() || "Watch Guard web user",
      phone: payload.controlForm.phone.trim() || undefined,
      email: payload.trustForm.email.trim() || undefined,
      meta: {
        trustContactName: payload.trustForm.fullName,
        trustRelationType: payload.trustForm.relationType,
      },
    },
    device: {
      stableDeviceKey: stableOverride || undefined,
      appInstallId: installId,
      clientDeviceId: `web:${installId}`,
      deviceKind: "phone",
      platform: "web",
      label: payload.controlForm.watchModel || "Web preview",
      capabilities: {
        webPreview: true,
        healthChunks: true,
        locationChunks: true,
        snapshots: true,
        sourceType: payload.controlForm.sourceType,
      },
      permissionState: {
        webLocation: payload.wards.some((ward) => ward.permissions.location),
        webVitals: payload.wards.some((ward) => ward.permissions.vitals),
        webAlerts: payload.wards.some((ward) => ward.permissions.alerts),
      },
      meta: {
        source: "Preview",
        selectedWardId: payload.selectedWardId,
        wardCount: payload.wards.length,
      },
    },
    ...(deviceKey ? { deviceKey } : {}),
  })) as RegistrationResponse;

  const deviceId = registration.device?.id?.trim() || "";
  if (!deviceId) {
    throw new Error("Device registration response is missing device.id");
  }
  const stableDeviceKey =
    registration.device?.stable_device_key?.trim() ||
    registration.device?.stableDeviceKey?.trim() ||
    "";
  window.localStorage.setItem(serverDeviceIdKey, deviceId);
  window.localStorage.setItem(serverStableKey, stableDeviceKey);
  return { deviceId, stableDeviceKey };
}

async function uploadHealthChunk(
  payload: PreviewSyncPayload,
  deviceId: string,
  installId: string,
  currentFingerprint: string,
): Promise<void> {
  const sampledAt = new Date().toISOString();
  const samples = payload.wards
    .filter((ward) => ward.lastPulse > 0 || ward.spo2 > 0 || ward.batteryPct > 0)
    .slice(0, 30)
    .map((ward) => ({
      t: sampledAt,
      hr: ward.lastPulse > 0 ? ward.lastPulse : undefined,
      spo2: ward.spo2 > 0 ? ward.spo2 : undefined,
      battery: ward.batteryPct > 0 ? ward.batteryPct : undefined,
      source: "web_preview",
      pkg: "dok26-preview",
    }));
  if (samples.length === 0) {
    return;
  }

  const deviceKey = configValue("deviceKey", "watch_guard.preview.device_key.v1");
  await postJson("/mobile/health/chunks", {
    deviceId,
    chunkKey: `web-health:${installId}:${currentFingerprint}`,
    sourceAdapterId: "web_preview",
    samples,
    ...(deviceKey ? { deviceKey } : {}),
  });
}

async function uploadLocationChunk(
  payload: PreviewSyncPayload,
  deviceId: string,
  installId: string,
  currentFingerprint: string,
): Promise<void> {
  const measuredAt = new Date().toISOString();
  const points = payload.wards
    .map((ward) => parseCoordinate(ward.locationLabel))
    .filter((point): point is { lat: number; lon: number } => point != null)
    .slice(0, 30)
    .map((point) => ({
      t: measuredAt,
      lat: point.lat,
      lon: point.lon,
      acc: 250,
      p: "web_preview",
    }));
  if (points.length === 0) {
    return;
  }

  const deviceKey = configValue("deviceKey", "watch_guard.preview.device_key.v1");
  await postJson("/mobile/location/chunks", {
    deviceId,
    chunkKey: `web-location:${installId}:${currentFingerprint}`,
    sourceAdapterId: "web_preview",
    points,
    ...(deviceKey ? { deviceKey } : {}),
  });
}

async function uploadSnapshot(
  payload: PreviewSyncPayload,
  deviceId: string,
  installId: string,
  currentFingerprint: string,
): Promise<void> {
  const deviceKey = configValue("deviceKey", "watch_guard.preview.device_key.v1");
  await postJson("/mobile/snapshots", {
    deviceId,
    snapshotKey: `web-snapshot:${installId}:${currentFingerprint}`,
    recordedAt: new Date().toISOString(),
    runtimeState: {
      platform: "web",
      selectedWardId: payload.selectedWardId,
      sourceType: payload.controlForm.sourceType,
      online: window.navigator.onLine,
    },
    permissionState: {
      location: payload.wards.some((ward) => ward.permissions.location),
      vitals: payload.wards.some((ward) => ward.permissions.vitals),
      alerts: payload.wards.some((ward) => ward.permissions.alerts),
    },
    healthConnectState: {
      source: "web_preview",
      available: false,
    },
    locationState: {
      source: "web_preview",
      hasCoordinates: payload.wards.some((ward) => parseCoordinate(ward.locationLabel) != null),
    },
    appState: {
      settings: payload.settings,
      wardCount: payload.wards.length,
    },
    raw: payload,
    ...(deviceKey ? { deviceKey } : {}),
  });
}

export async function syncPreviewStateToServer(
  payload: PreviewSyncPayload,
): Promise<PreviewSyncResult> {
  if (!hasMeaningfulData(payload)) {
    return { status: "skipped", message: "No web data to sync." };
  }

  const currentFingerprint = fingerprint(payload);
  if (window.localStorage.getItem(lastFingerprintKey) === currentFingerprint) {
    return { status: "skipped", message: "Web state already synced." };
  }

  try {
    await getJson("/health/ready");
    const installId = loadOrCreateInstallId();
    const registration = await registerDevice(payload, installId);
    await uploadHealthChunk(payload, registration.deviceId, installId, currentFingerprint);
    await uploadLocationChunk(payload, registration.deviceId, installId, currentFingerprint);
    await uploadSnapshot(payload, registration.deviceId, installId, currentFingerprint);
    window.localStorage.setItem(lastFingerprintKey, currentFingerprint);
    return {
      status: "ok",
      message: "Web state synced.",
      serverDeviceId: registration.deviceId,
    };
  } catch (error) {
    return {
      status: "failed",
      message: error instanceof Error ? error.message : String(error),
    };
  }
}
