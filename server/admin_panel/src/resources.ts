import { AutoCreate, AutoEdit, AutoList, AutoShow } from "./components/AutoResource";
import { DeviceShow } from "./components/DeviceDetail";
import { DeviceOnlyList } from "./components/DeviceOnlyList";

export const managementResources = [
  {
    name: "only_devices",
    label: "Only device",
    list: DeviceOnlyList,
    edit: undefined,
    create: undefined,
    show: DeviceShow
  },
  {
    name: "devices",
    label: "Devices",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: DeviceShow
  },
  {
    name: "users",
    label: "Users",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "device_keys",
    label: "Device Keys",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "sync_cursors",
    label: "Sync Cursors",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  }
] as const;

export const dataResources = [
  {
    name: "location_chunks",
    label: "Location Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "health_chunks",
    label: "Health Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "runtime_log_chunks",
    label: "Runtime Log Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "device_snapshots",
    label: "Device Snapshots",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "device_diagnostics_latest",
    label: "Diagnostics Latest",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  },
  {
    name: "device_map_latest",
    label: "Latest Location",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  }
] as const;

export const resources = [...managementResources, ...dataResources] as const;
