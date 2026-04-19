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
    name: "dok26.trust_links",
    label: "Trust Links",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.wearable_devices",
    label: "Wearable Devices",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.sync_states",
    label: "Sync States",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.sensor_samples",
    label: "Sensor Samples",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.location_samples",
    label: "Location Samples",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.alerts",
    label: "Alerts",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  },
  {
    name: "dok26.medical_cards",
    label: "Medical Cards",
    list: AutoList,
    edit: AutoEdit,
    create: AutoCreate,
    show: AutoShow
  }
] as const;
