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
import type { ReactElement } from "react";
import { adminApiUrl, adminHttpClient, parseResource } from "../utils/adminApi";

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

const formatJsonText = (value: unknown): string => {
  if (value == null || value === "") {
    return "";
  }
  if (typeof value === "string") {
    return value;
  }
  try {
    return JSON.stringify(value, null, 2);
  } catch {
    return String(value);
  }
};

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
        render={(record) => formatJsonText(record?.[column.name])}
      />
    );
  }

  return <TextField key={column.name} source={column.name} />;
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
    const [schema, table] = parseResource(resource);

    setIsLoading(true);
    setError(null);

    adminHttpClient(`${adminApiUrl}/${schema}/${table}/columns`)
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
  const rowClick = resource?.endsWith("_latest") ? "show" : "edit";

  return (
    <List perPage={25} sort={{ field: "updated_at", order: "DESC" }}>
      <ColumnsLoader>
        {(columns) => {
          const visibleColumns = columns.slice(0, 8);
          return <Datagrid rowClick={rowClick}>{visibleColumns.map(renderField)}</Datagrid>;
        }}
      </ColumnsLoader>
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
