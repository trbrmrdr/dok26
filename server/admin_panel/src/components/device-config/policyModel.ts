import type { AdminRecord } from "../device-detail/types";
import type { PhoneConfigFormState, PolicyPresetMode } from "./types";

export const phoneConfigFormFromPolicy = (policy: AdminRecord | null): PhoneConfigFormState => {
  const modules = policy?.modules || {};
  const notice = policy?.notice || {};
  const noticeBody = String(notice.body || "").trim();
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
    noticeEnabled: noticeBody.length > 0 && notice.enabled !== false,
    noticeTitle: String(notice.title || ""),
    noticeBody
  };
};

const numberField = (value: string, fallback: number): number => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? Math.round(parsed) : fallback;
};

const hashText = (value: string): string => {
  let hash = 0x811c9dc5;
  for (let index = 0; index < value.length; index += 1) {
    hash ^= value.charCodeAt(index);
    hash = Math.imul(hash, 0x01000193);
  }
  return (hash >>> 0).toString(36).padStart(7, "0");
};

export const phoneConfigNoticeIdFromForm = (form: PhoneConfigFormState): string => {
  const body = form.noticeBody.trim();
  if (!body) {
    return "";
  }
  const title = form.noticeTitle.trim() || "Watch Guard";
  return `notice-${hashText(`${title}\n${body}`)}`;
};

export const phoneConfigPayloadFromForm = (form: PhoneConfigFormState): AdminRecord => {
  const revision = form.revision.trim() || `admin-policy-${new Date().toISOString()}`;
  const noticeBody = form.noticeBody.trim();
  const noticeTitle = form.noticeTitle.trim() || "Watch Guard";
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
    notice: noticeBody
      ? {
          enabled: form.noticeEnabled,
          id: phoneConfigNoticeIdFromForm(form),
          title: noticeTitle,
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
      noticeEnabled: false,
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
      noticeEnabled: false,
      noticeTitle: "Watch Guard",
      noticeBody: "Сервер перевёл приложение в экономный режим сбора."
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
    noticeEnabled: false,
    noticeTitle: "Watch Guard",
    noticeBody: "Сервер вернул приложение в обычный режим сбора."
  };
};

export const phoneConfigSummaryRows = (form: PhoneConfigFormState): Array<[string, string]> => {
  return [
    ["Revision", form.revision || "-"],
    ["Watch refresh", `${form.latestSyncSeconds} sec`],
    ["GPS capture", `${form.gpsIntervalSeconds} sec`],
    ["GPS accuracy", `${form.gpsAccuracyTargetM} m`],
    ["Poor accuracy retry", `${form.gpsRetryPoorAccuracySeconds} sec`],
    ["GPS min distance", `${form.gpsMinDistanceM} m`],
    ["Local queue upload", `${form.uploadIntervalSeconds} sec`],
    ["Max chunk", form.uploadMaxChunkSize],
    ["Update check", `${form.appUpdateCheckIntervalSeconds} sec`],
    ["Custom notice", form.noticeEnabled && form.noticeBody.trim() ? "on" : "off"]
  ];
};
