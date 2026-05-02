export type AdminRecord = Record<string, any>;

export type DeviceScopeMode = "single" | "linked" | "owner";

export interface DeviceDetailResponse {
  id: string;
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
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
