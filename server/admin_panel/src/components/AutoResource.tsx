import { useEffect, useState } from "react";
import {
  BooleanField,
  BooleanInput,
  BulkDeleteButton,
  Create,
  CreateButton,
  DatagridConfigurable,
  DateField,
  DateInput,
  DateTimeInput,
  Edit,
  ExportButton,
  FilterButton,
  FunctionField,
  List,
  Loading,
  NumberField,
  NumberInput,
  Show,
  SelectColumnsButton,
  SimpleForm,
  SimpleShowLayout,
  TextField,
  TextInput,
  TopToolbar,
  useResourceDefinition,
  useResourceContext
} from "react-admin";
import { Box } from "@mui/material";
import type { ReactElement } from "react";
import { JsonBlock, formatJsonText } from "./JsonBlock";
import { adminApiUrl, adminHttpClient, getResourcePath } from "../utils/adminApi";

type ColumnMetadata = {
  name: string;
  dataType: string;
  udtName: string;
};

const JSON_TYPES = new Set(["json", "jsonb"]);
const BOOLEAN_TYPES = new Set(["boolean"]);
const NUMBER_TYPES = new Set([
  "integer",
  "bigint",
  "smallint",
  "numeric",
  "real",
  "double precision"
]);
const DATE_TYPES = new Set(["date"]);
const TIMESTAMP_TYPES = new Set(["timestamp without time zone", "timestamp with time zone"]);
const READ_ONLY_RESOURCES = new Set(["device_map_latest", "device_diagnostics_latest"]);
const COMMON_ALWAYS_ON_FILTERS = new Set([
  "q",
  "device_id",
  "owner_user_id",
  "stable_device_key",
  "status",
  "created_at_from",
  "created_at_to",
  "updated_at_from",
  "updated_at_to",
  "recorded_start_at_from",
  "recorded_end_at_to",
  "last_seen_at_from",
  "last_seen_at_to"
]);

const previewValue = (value: unknown): string => {
  const text = formatJsonText(value);
  return text.length > 120 ? `${text.slice(0, 117)}...` : text;
};

const isLongTextColumn = (column: ColumnMetadata): boolean => {
  return (
    JSON_TYPES.has(column.dataType) ||
    column.name.includes("payload") ||
    column.name.includes("meta") ||
    column.name.includes("notes") ||
    column.name.includes("context")
  );
};

const renderField = (column: ColumnMetadata): ReactElement => {
  if (BOOLEAN_TYPES.has(column.dataType)) {
    return <BooleanField key={column.name} source={column.name} />;
  }

  if (NUMBER_TYPES.has(column.dataType)) {
    return <NumberField key={column.name} source={column.name} />;
  }

  if (DATE_TYPES.has(column.dataType)) {
    return <DateField key={column.name} source={column.name} />;
  }

  if (TIMESTAMP_TYPES.has(column.dataType)) {
    return <DateField key={column.name} source={column.name} showTime />;
  }

  if (JSON_TYPES.has(column.dataType) || isLongTextColumn(column)) {
    return (
      <FunctionField
        key={column.name}
        source={column.name}
        label={column.name}
        sortable
        render={(record) => previewValue(record?.[column.name])}
      />
    );
  }

  return <TextField key={column.name} source={column.name} />;
};

const renderInput = (column: ColumnMetadata): ReactElement | null => {
  if (column.name === "id") {
    return null;
  }

  if (BOOLEAN_TYPES.has(column.dataType)) {
    return <BooleanInput key={column.name} source={column.name} />;
  }

  if (NUMBER_TYPES.has(column.dataType)) {
    return <NumberInput key={column.name} source={column.name} fullWidth />;
  }

  if (DATE_TYPES.has(column.dataType)) {
    return <DateInput key={column.name} source={column.name} fullWidth />;
  }

  if (TIMESTAMP_TYPES.has(column.dataType)) {
    return <DateTimeInput key={column.name} source={column.name} fullWidth />;
  }

  if (JSON_TYPES.has(column.dataType)) {
    return (
      <TextInput
        key={column.name}
        source={column.name}
        multiline
        minRows={6}
        fullWidth
        format={formatJsonText}
      />
    );
  }

  return (
    <TextInput
      key={column.name}
      source={column.name}
      multiline={isLongTextColumn(column)}
      minRows={isLongTextColumn(column) ? 4 : undefined}
      fullWidth
    />
  );
};

const renderShowField = (column: ColumnMetadata): ReactElement => {
  if (BOOLEAN_TYPES.has(column.dataType)) {
    return <BooleanField key={column.name} source={column.name} />;
  }

  if (NUMBER_TYPES.has(column.dataType)) {
    return <NumberField key={column.name} source={column.name} />;
  }

  if (DATE_TYPES.has(column.dataType)) {
    return <DateField key={column.name} source={column.name} />;
  }

  if (TIMESTAMP_TYPES.has(column.dataType)) {
    return <DateField key={column.name} source={column.name} showTime />;
  }

  if (JSON_TYPES.has(column.dataType) || isLongTextColumn(column)) {
    return (
      <FunctionField
        key={column.name}
        source={column.name}
        label={column.name}
        render={(record) => <JsonBlock value={record?.[column.name]} />}
      />
    );
  }

  return <TextField key={column.name} source={column.name} />;
};

const isDateOrTimestampColumn = (column: ColumnMetadata): boolean => {
  return DATE_TYPES.has(column.dataType) || TIMESTAMP_TYPES.has(column.dataType);
};

const makeDateRangeFilters = (column: ColumnMetadata): ReactElement[] => {
  const Input = TIMESTAMP_TYPES.has(column.dataType) ? DateTimeInput : DateInput;
  return ["from", "to"].map((suffix) => {
    const source = `${column.name}_${suffix}`;
    return (
      <Input
        key={source}
        source={source}
        label={`${column.name} ${suffix}`}
        alwaysOn={COMMON_ALWAYS_ON_FILTERS.has(source)}
      />
    );
  });
};

const buildFilters = (columns: ColumnMetadata[]): ReactElement[] => {
  return [
    <TextInput key="q" source="q" label="Search" alwaysOn />,
    ...columns.flatMap((column) => {
      if (column.name === "id") {
        return [<TextInput key={column.name} source={column.name} label={column.name} />];
      }

      if (isDateOrTimestampColumn(column)) {
        return makeDateRangeFilters(column);
      }

      if (BOOLEAN_TYPES.has(column.dataType)) {
        return (
          <BooleanInput
            key={column.name}
            source={column.name}
            label={column.name}
            alwaysOn={COMMON_ALWAYS_ON_FILTERS.has(column.name)}
          />
        );
      }

      if (NUMBER_TYPES.has(column.dataType)) {
        return (
          <NumberInput
            key={column.name}
            source={column.name}
            label={column.name}
            alwaysOn={COMMON_ALWAYS_ON_FILTERS.has(column.name)}
          />
        );
      }

      return (
        <TextInput
          key={column.name}
          source={column.name}
          label={column.name}
          alwaysOn={COMMON_ALWAYS_ON_FILTERS.has(column.name)}
        />
      );
    })
  ];
};

const getDefaultSort = (columns: ColumnMetadata[]): string => {
  if (columns.some((column) => column.name === "updated_at")) {
    return "updated_at";
  }
  if (columns.some((column) => column.name === "recorded_end_at")) {
    return "recorded_end_at";
  }
  if (columns.some((column) => column.name === "recorded_at")) {
    return "recorded_at";
  }
  return columns[0]?.name || "id";
};

const getColumnPreferenceKey = (resource?: string): string => {
  return `admin.${resource || "resource"}.datagrid.v2`;
};

const getDefaultHiddenColumns = (columns: ColumnMetadata[]): string[] => {
  return columns
    .filter((column) => JSON_TYPES.has(column.dataType) || isLongTextColumn(column))
    .map((column) => column.name);
};

const isWritableResource = (resource?: string): boolean => {
  return Boolean(resource && !READ_ONLY_RESOURCES.has(resource));
};

const BulkActions = () => {
  return (
    <BulkDeleteButton
      mutationMode="pessimistic"
      label="Delete selected"
      confirmTitle="Delete selected rows"
      confirmContent="Selected rows will be permanently deleted from the database."
      confirmColor="warning"
    />
  );
};

const ListActions = ({ preferenceKey }: { preferenceKey: string }) => {
  const { hasCreate } = useResourceDefinition();

  return (
    <TopToolbar>
      <SelectColumnsButton preferenceKey={preferenceKey} />
      <FilterButton />
      {hasCreate ? <CreateButton /> : null}
      <ExportButton />
    </TopToolbar>
  );
};

const useResourceColumns = (): {
  columns: ColumnMetadata[];
  isLoading: boolean;
  error: string | null;
} => {
  const resource = useResourceContext();
  const [columns, setColumns] = useState<ColumnMetadata[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!resource) {
      return;
    }

    let active = true;
    const resourcePath = getResourcePath(resource);

    setIsLoading(true);
    setError(null);

    adminHttpClient(`${adminApiUrl}/resources/${resourcePath}/columns`)
      .then(({ json }) => {
        if (!active) {
          return;
        }
        setColumns((json as { columns: ColumnMetadata[] }).columns || []);
      })
      .catch((loadError) => {
        if (!active) {
          return;
        }
        setError(loadError?.message || "Failed to load columns");
      })
      .finally(() => {
        if (active) {
          setIsLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [resource]);

  return { columns, isLoading, error };
};

const ColumnsLoader = ({
  children
}: {
  children: (columns: ColumnMetadata[]) => ReactElement;
}) => {
  const { columns, isLoading, error } = useResourceColumns();

  if (isLoading) {
    return <Loading />;
  }

  if (error) {
    return <div>{error}</div>;
  }

  return children(columns);
};

export const AutoList = () => {
  const resource = useResourceContext();
  const { columns, isLoading, error } = useResourceColumns();
  const rowClick = resource === "devices" || resource?.endsWith("_latest") ? "show" : "edit";
  const preferenceKey = getColumnPreferenceKey(resource);
  const canDeleteRows = isWritableResource(resource);

  if (isLoading) {
    return <Loading />;
  }

  if (error) {
    return <Box>{error}</Box>;
  }

  return (
    <List
      actions={<ListActions preferenceKey={preferenceKey} />}
      filters={buildFilters(columns)}
      perPage={25}
      sort={{ field: getDefaultSort(columns), order: "DESC" }}
    >
      <DatagridConfigurable
        bulkActionButtons={canDeleteRows ? <BulkActions /> : false}
        omit={getDefaultHiddenColumns(columns)}
        preferenceKey={preferenceKey}
        rowClick={rowClick}
      >
        {columns.map(renderField)}
      </DatagridConfigurable>
    </List>
  );
};

export const AutoEdit = () => {
  return (
    <Edit mutationMode="pessimistic">
      <ColumnsLoader>
        {(columns) => <SimpleForm>{columns.map(renderInput).filter(Boolean)}</SimpleForm>}
      </ColumnsLoader>
    </Edit>
  );
};

export const AutoCreate = () => {
  return (
    <Create>
      <ColumnsLoader>
        {(columns) => <SimpleForm>{columns.map(renderInput).filter(Boolean)}</SimpleForm>}
      </ColumnsLoader>
    </Create>
  );
};

export const AutoShow = () => {
  return (
    <Show>
      <ColumnsLoader>
        {(columns) => <SimpleShowLayout>{columns.map(renderShowField)}</SimpleShowLayout>}
      </ColumnsLoader>
    </Show>
  );
};
