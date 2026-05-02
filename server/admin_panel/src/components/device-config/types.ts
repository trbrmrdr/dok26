import type { AdminRecord } from "../device-detail/types";

export type PolicyPresetMode = "fast" | "normal" | "battery" | "paused";

export interface PhoneConfigFormState {
  revision: string;
  latestSyncSeconds: string;
  gpsIntervalSeconds: string;
  gpsAccuracyTargetM: string;
  gpsRetryPoorAccuracySeconds: string;
  gpsMinDistanceM: string;
  uploadIntervalSeconds: string;
  uploadMaxChunkSize: string;
  appUpdateCheckIntervalSeconds: string;
  appUpdateMetadataUrl: string;
  gps: boolean;
  healthConnect: boolean;
  ble: boolean;
  upload: boolean;
  appUpdate: boolean;
  appUpdateAutoDownload: boolean;
  appUpdateAutoInstall: boolean;
  noticeId: string;
  noticeTitle: string;
  noticeBody: string;
}

export type PolicyResponse = {
  ok?: boolean;
  policy?: AdminRecord | null;
};
