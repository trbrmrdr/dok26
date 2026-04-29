import { AutoCreate, AutoEdit, AutoList, AutoShow } from "./components/AutoResource";
import { DeviceShow } from "./components/DeviceDetail";

export const resources = [
  {
    name: "users",
    label: "Users",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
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
  },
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
    name: "device_snapshots",
    label: "Device Snapshots",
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
    name: "device_map_latest",
    label: "Map Latest",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  },
  {
    name: "device_diagnostics_latest",
    label: "Diagnostics Latest",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  }
] as const;
