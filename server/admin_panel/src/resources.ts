import { AutoCreate, AutoEdit, AutoList, AutoShow } from "./components/AutoResource";

export const resources = [
  {
    name: "dok26.users",
    label: "Users",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.devices",
    label: "Devices",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.device_keys",
    label: "Device Keys",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.sync_cursors",
    label: "Sync Cursors",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.location_chunks",
    label: "Location Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.health_chunks",
    label: "Health Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.device_snapshots",
    label: "Device Snapshots",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.runtime_log_chunks",
    label: "Runtime Log Chunks",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.device_map_latest",
    label: "Map Latest",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  },
  {
    name: "dok26.device_diagnostics_latest",
    label: "Diagnostics Latest",
    list: AutoList,
    edit: undefined,
    create: undefined,
    show: AutoShow
  }
] as const;
