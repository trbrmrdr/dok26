export type AdminRecord = Record<string, any>;

export type DeviceScopeMode = "single" | "linked" | "owner";

export interface DeviceDetailResponse {
  id: string;
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
  filterOptions?: {
    appVersions?: string[];
    packageNames?: string[];
  };
  recent?: {
    locationChunks?: AdminRecord[];
    healthChunks?: AdminRecord[];
    runtimeLogChunks?: AdminRecord[];
    snapshots?: AdminRecord[];
  };
  scope?: {
    mode: DeviceScopeMode;
    deviceIds: string[];
    devices: AdminRecord[];
  };
}

export interface DeviceFilters {
  appVersion: string;
  packageName: string;
  sourceDeviceId: string;
  status: string;
}
