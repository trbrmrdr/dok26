import type { AdminRecord } from "../device-detail/types";
import type { PhoneConfigFormState, PolicyPresetMode } from "./types";

export const phoneConfigFormFromPolicy = (policy: AdminRecord | null): PhoneConfigFormState => {
  const modules = policy?.modules || {};
  const notice = policy?.notice || {};
  return {
    revision: String(policy?.revision || ""),
    latestSyncSeconds: String(policy?.latestSyncSeconds ?? 60),
    gpsIntervalSeconds: String(policy?.gpsIntervalSeconds ?? 60),
    gpsAccuracyTargetM: String(policy?.gpsAccuracyTargetM ?? 150),
    gpsRetryPoorAccuracySeconds: String(policy?.gpsRetryPoorAccuracySeconds ?? 30),
    gpsMinDistanceM: String(policy?.gpsMinDistanceM ?? 50),
    uploadIntervalSeconds: String(policy?.uploadIntervalSeconds ?? 30),
    uploadMaxChunkSize: String(policy?.uploadMaxChunkSize ?? 30),
    appUpdateCheckIntervalSeconds: String(policy?.appUpdateCheckIntervalSeconds ?? 60),
    appUpdateMetadataUrl: String(policy?.appUpdateMetadataUrl || ""),
    gps: modules.gps !== false,
    healthConnect: modules.healthConnect !== false,
    ble: modules.ble !== false,
    upload: modules.upload !== false,
    appUpdate: modules.appUpdate !== false,
    appUpdateAutoDownload: policy?.appUpdateAutoDownload !== false,
    appUpdateAutoInstall: policy?.appUpdateAutoInstall !== false,
    noticeId: String(notice.id || ""),
    noticeTitle: String(notice.title || ""),
    noticeBody: String(notice.body || "")
  };
};

const numberField = (value: string, fallback: number): number => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.round(parsed) : fallback;
};

export const phoneConfigPayloadFromForm = (form: PhoneConfigFormState): AdminRecord => {
  const revision = form.revision.trim() || `admin-policy-${new Date().toISOString()}`;
  const noticeBody = form.noticeBody.trim();
  return {
    revision,
    latestSyncSeconds: numberField(form.latestSyncSeconds, 60),
    gpsIntervalSeconds: numberField(form.gpsIntervalSeconds, 60),
    gpsAccuracyTargetM: numberField(form.gpsAccuracyTargetM, 150),
    gpsRetryPoorAccuracySeconds: numberField(form.gpsRetryPoorAccuracySeconds, 30),
    gpsMinDistanceM: numberField(form.gpsMinDistanceM, 50),
    uploadIntervalSeconds: numberField(form.uploadIntervalSeconds, 30),
    uploadMaxChunkSize: numberField(form.uploadMaxChunkSize, 30),
    appUpdateCheckIntervalSeconds: numberField(form.appUpdateCheckIntervalSeconds, 60),
    appUpdateMetadataUrl: form.appUpdateMetadataUrl.trim(),
    appUpdateAutoDownload: form.appUpdateAutoDownload,
    appUpdateAutoInstall: form.appUpdateAutoInstall,
    modules: {
      gps: form.gps,
      healthConnect: form.healthConnect,
      ble: form.ble,
      upload: form.upload,
      appUpdate: form.appUpdate
    },
    notice: noticeBody
      ? {
          id: form.noticeId.trim() || revision,
          title: form.noticeTitle.trim() || "Watch Guard",
          body: noticeBody
        }
      : null
  };
};

export const phoneConfigSignature = (form: PhoneConfigFormState): string => {
  return JSON.stringify(form);
};

export const phoneConfigPreset = (
  current: PhoneConfigFormState,
  mode: PolicyPresetMode
): PhoneConfigFormState => {
  const stamp = new Date().toISOString();
  if (mode === "fast") {
    return {
      ...current,
      revision: `fast-${stamp}`,
      latestSyncSeconds: "30",
      gpsIntervalSeconds: "5",
      gpsAccuracyTargetM: "150",
      gpsRetryPoorAccuracySeconds: "30",
      gpsMinDistanceM: "0",
      uploadIntervalSeconds: "5",
      uploadMaxChunkSize: "30",
      appUpdateCheckIntervalSeconds: "60",
      gps: true,
      healthConnect: true,
      ble: true,
      upload: true,
      appUpdate: true,
      noticeId: `fast-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер активировал быстрый сбор данных."
    };
  }
  if (mode === "battery") {
    return {
      ...current,
      revision: `battery-${stamp}`,
      latestSyncSeconds: "300",
      gpsIntervalSeconds: "300",
      gpsAccuracyTargetM: "250",
      gpsRetryPoorAccuracySeconds: "120",
      gpsMinDistanceM: "100",
      uploadIntervalSeconds: "120",
      uploadMaxChunkSize: "30",
      appUpdateCheckIntervalSeconds: "600",
      gps: true,
      healthConnect: true,
      ble: true,
      upload: true,
      appUpdate: true,
      noticeId: `battery-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер перевёл приложение в экономный режим сбора."
    };
  }
  if (mode === "paused") {
    return {
      ...current,
      revision: `paused-${stamp}`,
      gps: false,
      healthConnect: false,
      ble: false,
      upload: true,
      appUpdate: true,
      noticeId: `paused-${stamp}`,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер временно остановил сбор GPS и health/watch данных."
    };
  }
  return {
    ...current,
    revision: `normal-${stamp}`,
    latestSyncSeconds: "60",
    gpsIntervalSeconds: "60",
    gpsAccuracyTargetM: "150",
    gpsRetryPoorAccuracySeconds: "30",
    gpsMinDistanceM: "50",
    uploadIntervalSeconds: "30",
    uploadMaxChunkSize: "30",
    appUpdateCheckIntervalSeconds: "60",
    gps: true,
    healthConnect: true,
    ble: true,
    upload: true,
    appUpdate: true,
    noticeId: `normal-${stamp}`,
    noticeTitle: "Watch Guard",
    noticeBody: "Сервер вернул приложение в обычный режим сбора."
  };
};

export const phoneConfigSummaryRows = (form: PhoneConfigFormState): Array<[string, string]> => {
  return [
    ["Revision", form.revision || "-"],
    ["Watch refresh", form.ble || form.healthConnect ? `${form.latestSyncSeconds} sec` : "off"],
    ["GPS capture", form.gps ? `${form.gpsIntervalSeconds} sec` : "off"],
    ["Local queue upload", form.upload ? `${form.uploadIntervalSeconds} sec` : "off"],
    ["Max chunk", form.uploadMaxChunkSize],
    ["Health Connect", form.healthConnect ? "on" : "off"],
    ["BLE/watch", form.ble ? "on" : "off"],
    ["App update", form.appUpdate ? "on" : "off"]
  ];
};
