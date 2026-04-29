import { useEffect, useState } from "react";
import {
  BooleanField,
  BooleanInput,
  Create,
  Datagrid,
  DateField,
  DateInput,
  DateTimeInput,
  Edit,
  FunctionField,
  List,
  Loading,
  NumberField,
  NumberInput,
  Show,
  SimpleForm,
  SimpleShowLayout,
  TextField,
  TextInput,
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

const makeFilter = (columns: ColumnMetadata[], source: string): ReactElement | null => {
  const columnNames = new Set(columns.map((column) => column.name));
  const dateFromMatch = source.match(/^(.+)_from$/);
  const dateToMatch = source.match(/^(.+)_to$/);

  if (dateFromMatch || dateToMatch) {
    const baseColumn = (dateFromMatch || dateToMatch)![1];
    if (!columnNames.has(baseColumn)) {
      return null;
    }
    return (
      <DateTimeInput
        key={source}
        source={source}
        label={source}
        alwaysOn={source === "recorded_start_at_from" || source === "recorded_end_at_to"}
      />
    );
  }

  if (!columnNames.has(source)) {
    return null;
  }

  return (
    <TextInput
      key={source}
      source={source}
      label={source}
      alwaysOn={source === "device_id" || source === "status"}
    />
  );
};

const buildFilters = (columns: ColumnMetadata[]): ReactElement[] => {
  return [
    "device_id",
    "owner_user_id",
    "stable_device_key",
    "device_kind",
    "platform",
    "vendor",
    "model",
    "status",
    "recorded_start_at_from",
    "recorded_end_at_to",
    "created_at_from",
    "created_at_to",
    "updated_at_from",
    "updated_at_to",
    "last_seen_at_from",
    "last_seen_at_to",
    "max_level",
    "sync_scope"
  ]
    .map((source) => makeFilter(columns, source))
    .filter((filter): filter is ReactElement => filter != null);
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

  if (isLoading) {
    return <Loading />;
  }

  if (error) {
    return <Box>{error}</Box>;
  }

  return (
    <List
      filters={buildFilters(columns)}
      perPage={25}
      sort={{ field: getDefaultSort(columns), order: "DESC" }}
    >
      <Datagrid rowClick={rowClick}>{columns.slice(0, 10).map(renderField)}</Datagrid>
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
