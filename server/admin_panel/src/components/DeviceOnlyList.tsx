import {
  Datagrid,
  DateField,
  FilterButton,
  FunctionField,
  List,
  TextField,
  TextInput,
  TopToolbar
} from "react-admin";
import type { ReactElement } from "react";

const deviceFilters: ReactElement[] = [
  <TextInput key="q" source="q" label="Поиск устройства" alwaysOn />,
  <TextInput key="status" source="status" label="Статус" alwaysOn />,
  <TextInput key="platform" source="platform" label="Платформа" />,
  <TextInput key="vendor" source="vendor" label="Производитель" />,
  <TextInput key="model" source="model" label="Модель" />,
  <TextInput key="app_version" source="app_version" label="Версия приложения" />
];

const DeviceOnlyActions = () => (
  <TopToolbar>
    <FilterButton />
  </TopToolbar>
);

export const DeviceOnlyList = () => {
  return (
    <List
      actions={<DeviceOnlyActions />}
      filters={deviceFilters}
      perPage={50}
      sort={{ field: "last_seen_at", order: "DESC" }}
      title="Только устройства"
    >
      <Datagrid bulkActionButtons={false} rowClick="show">
        <FunctionField
          label="Устройство"
          render={(record) => {
            const label = record?.display_label || record?.label || [record?.vendor, record?.model].filter(Boolean).join(" ");
            return label || record?.id || "-";
          }}
        />
        <TextField source="status" label="Статус" />
        <TextField source="platform" label="Платформа" />
        <TextField source="vendor" label="Производитель" />
        <TextField source="model" label="Модель" />
        <TextField source="os_version" label="Android / OS" />
        <FunctionField
          label="Строк"
          render={(record) => record?.device_record_count || 1}
        />
        <FunctionField
          label="Stable keys"
          render={(record) => record?.stable_key_count || 1}
        />
        <FunctionField
          label="Версии"
          render={(record) => Array.isArray(record?.app_versions) ? record.app_versions.join(", ") : record?.app_version || "-"}
        />
        <FunctionField
          label="Пакеты"
          render={(record) => Array.isArray(record?.package_names) ? record.package_names.join(", ") : record?.package_name || "-"}
        />
        <DateField source="group_last_seen_at" label="Последний контакт" showTime />
      </Datagrid>
    </List>
  );
};
