import { useCallback, useEffect, useMemo, useState } from "react";
import type { MouseEvent, ReactNode, UIEvent } from "react";
import {
  Box,
  Button,
  Chip,
  FormControl,
  InputLabel,
  MenuItem,
  Paper,
  Select,
  Stack,
  Tab,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  Tabs,
  TextField,
  Typography
} from "@mui/material";
import { Loading, useNotify } from "react-admin";
import { adminApiUrl, adminHttpClient } from "../utils/adminApi";
import { DeviceTrackMap } from "./DeviceTrackMap";
import { JsonBlock, formatJsonText } from "./JsonBlock";

type AdminRecord = Record<string, any>;
type DeviceScopeMode = "single" | "linked" | "owner";
type SelectionSource = "locationPoints" | "locationChunks" | "healthSamples" | "runtimeEvents" | "snapshots";
type TimeRange = { startMs: number; endMs: number };

interface DiagnosticWindowResponse {
  device_id: string;
  scope?: {
    mode: DeviceScopeMode;
    deviceIds: string[];
    devices?: AdminRecord[];
  };
  locationChunks: AdminRecord[];
  locationPoints: AdminRecord[];
  healthSamples: AdminRecord[];
  runtimeEvents: AdminRecord[];
  runtimeEventsTotal?: number;
  snapshots: AdminRecord[];
  counts?: Record<string, number>;
}

interface RuntimeEventsResponse {
  data: AdminRecord[];
  total: number;
}

interface GeoJsonResponse {
  type: "FeatureCollection";
  device_id: string;
  features: Array<{
    type: "Feature";
    id: string;
    geometry: { type: "Point"; coordinates: number[] };
    properties: AdminRecord;
  }>;
  fallbackCoordinates: number[][];
}

interface TableColumn {
  key: string;
  label: string;
  render: (row: AdminRecord) => ReactNode;
}

const emptyWindow: DiagnosticWindowResponse = {
  device_id: "",
  healthSamples: [],
  locationChunks: [],
  locationPoints: [],
  runtimeEvents: [],
  snapshots: []
};

const sourceLabels: Record<SelectionSource, string> = {
  healthSamples: "Health samples",
  locationChunks: "GPS chunks",
  locationPoints: "GPS coordinates",
  runtimeEvents: "Runtime events",
  snapshots: "Snapshots"
};

const sourceOrder: SelectionSource[] = [
  "locationPoints",
  "locationChunks",
  "healthSamples",
  "runtimeEvents",
  "snapshots"
];

const sourceColor: Record<SelectionSource, string> = {
  healthSamples: "#dc2626",
  locationChunks: "#2563eb",
  locationPoints: "#0891b2",
  runtimeEvents: "#ea580c",
  snapshots: "#7c3aed"
};

const RUNTIME_EVENTS_PAGE_SIZE = 300;

const formatDateTime = (value: unknown): string => {
  if (!value) {
    return "-";
  }
  const parsed = new Date(String(value));
  if (Number.isNaN(parsed.getTime())) {
    return String(value);
  }
  return parsed.toLocaleString();
};

const formatShortDateTime = (value: unknown): string => {
  if (!value) {
    return "-";
  }
  const parsed = value instanceof Date
    ? value
    : new Date(typeof value === "number" ? value : String(value));
  if (Number.isNaN(parsed.getTime())) {
    return String(value);
  }
  return parsed.toLocaleString(undefined, {
    day: "2-digit",
    hour: "2-digit",
    minute: "2-digit",
    month: "2-digit"
  });
};

const formatValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "-";
  }
  if (typeof value === "object") {
    const formatted = formatJsonText(value).replace(/\s+/g, " ");
    return formatted.length > 140 ? `${formatted.slice(0, 140)}...` : formatted;
  }
  return String(value);
};

const toNumber = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const parseMs = (value: unknown): number | null => {
  if (!value) {
    return null;
  }
  const parsed = new Date(String(value));
  return Number.isNaN(parsed.getTime()) ? null : parsed.getTime();
};

const toDateTimeInputValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "";
  }
  const parsed = value instanceof Date
    ? value
    : new Date(typeof value === "number" ? value : String(value));
  if (Number.isNaN(parsed.getTime())) {
    return "";
  }
  const local = new Date(parsed.getTime() - parsed.getTimezoneOffset() * 60000);
  return local.toISOString().slice(0, 16);
};

const inputToIso = (value: string): string | null => {
  if (!value) {
    return null;
  }
  const parsed = new Date(value);
  return Number.isNaN(parsed.getTime()) ? null : parsed.toISOString();
};

const selectedRangeLabel = (range: TimeRange | null): string => {
  if (!range) {
    return "all loaded data";
  }
  return `${formatShortDateTime(range.startMs)} - ${formatShortDateTime(range.endMs)}`;
};

const getRowId = (row: AdminRecord, fallback: string): string => {
  return String(row.id || fallback);
};

const rowRange = (source: SelectionSource, row: AdminRecord): TimeRange | null => {
  const startValue =
    source === "locationChunks"
      ? row.recorded_start_at || row.recorded_end_at
      : source === "snapshots"
        ? row.recorded_at
        : source === "runtimeEvents"
          ? row.t || row.recorded_end_at
          : row.timestamp || row.recorded_end_at;
  const endValue =
    source === "locationChunks"
      ? row.recorded_end_at || row.recorded_start_at
      : startValue;
  const startMs = parseMs(startValue);
  const endMs = parseMs(endValue);
  if (startMs == null || endMs == null) {
    return null;
  }
  return {
    startMs: Math.min(startMs, endMs),
    endMs: Math.max(startMs, endMs)
  };
};

const overlapsRange = (source: SelectionSource, row: AdminRecord, range: TimeRange | null): boolean => {
  if (!range) {
    return true;
  }
  const current = rowRange(source, row);
  if (!current) {
    return false;
  }
  return current.startMs <= range.endMs && current.endMs >= range.startMs;
};

const rangeFromRows = (source: SelectionSource, rows: AdminRecord[]): TimeRange | null => {
  const ranges = rows
    .map((row) => rowRange(source, row))
    .filter((range): range is TimeRange => range != null);
  if (!ranges.length) {
    return null;
  }
  return {
    startMs: Math.min(...ranges.map((range) => range.startMs)),
    endMs: Math.max(...ranges.map((range) => range.endMs))
  };
};

const rangeFromWindow = (window: DiagnosticWindowResponse): TimeRange | null => {
  const ranges = sourceOrder.flatMap((source) =>
    getRows(window, source)
      .map((row) => rowRange(source, row))
      .filter((range): range is TimeRange => range != null)
  );
  if (!ranges.length) {
    return null;
  }
  return {
    startMs: Math.min(...ranges.map((range) => range.startMs)),
    endMs: Math.max(...ranges.map((range) => range.endMs))
  };
};

const getRows = (window: DiagnosticWindowResponse, source: SelectionSource): AdminRecord[] => {
  if (source === "locationPoints") {
    return window.locationPoints || [];
  }
  if (source === "locationChunks") {
    return window.locationChunks || [];
  }
  if (source === "healthSamples") {
    return window.healthSamples || [];
  }
  if (source === "runtimeEvents") {
    return window.runtimeEvents || [];
  }
  return window.snapshots || [];
};

const nearestRow = (
  source: SelectionSource,
  rows: AdminRecord[],
  targetMs: number | null
): { row: AdminRecord; deltaMin: number } | null => {
  if (targetMs == null) {
    return null;
  }

  let nearest: AdminRecord | null = null;
  let nearestDelta = Number.POSITIVE_INFINITY;
  for (const row of rows) {
    const range = rowRange(source, row);
    if (!range) {
      continue;
    }
    const mid = range.startMs + (range.endMs - range.startMs) / 2;
    const delta = Math.abs(mid - targetMs);
    if (delta < nearestDelta) {
      nearest = row;
      nearestDelta = delta;
    }
  }
  return nearest
    ? {
        row: nearest,
        deltaMin: Math.round(nearestDelta / 60000)
      }
    : null;
};

const buildQuery = (
  baseQuery: string,
  filters: {
    eventScope: string;
    from: string;
    level: string;
    operation: string;
    result: string;
    stage: string;
    tag: string;
    text: string;
    to: string;
  }
): string => {
  const params = new URLSearchParams(baseQuery);
  const fromIso = inputToIso(filters.from);
  const toIso = inputToIso(filters.to);

  if (fromIso) {
    params.set("from", fromIso);
  } else {
    params.delete("from");
  }
  if (toIso) {
    params.set("to", toIso);
  } else {
    params.delete("to");
  }

  [
    ["level", filters.level],
    ["eventScope", filters.eventScope],
    ["tag", filters.tag],
    ["text", filters.text],
    ["operation", filters.operation],
    ["stage", filters.stage],
    ["result", filters.result]
  ].forEach(([key, value]) => {
    const trimmed = value.trim();
    if (trimmed) {
      params.set(key, trimmed);
    } else {
      params.delete(key);
    }
  });

  params.set("locationLimit", "500");
  params.set("healthLimit", "1000");
  params.set("runtimeLimit", String(RUNTIME_EVENTS_PAGE_SIZE));
  params.set("snapshotLimit", "300");
  return params.toString();
};

const buildRuntimeEventsQuery = (baseQuery: string, page: number): string => {
  const params = new URLSearchParams(baseQuery);
  params.delete("locationLimit");
  params.delete("healthLimit");
  params.delete("runtimeLimit");
  params.delete("snapshotLimit");
  params.set("page", String(page));
  params.set("perPage", String(RUNTIME_EVENTS_PAGE_SIZE));
  params.set("order", "ASC");
  return params.toString();
};

const healthChartPoints = (rows: AdminRecord[]) => {
  return rows
    .map((row) => ({
      ...row,
      timestamp: String(row.timestamp || row.recorded_end_at || "")
    }))
    .filter((row) => parseMs(row.timestamp) != null);
};

const geojsonFromPoints = (
  deviceId: string,
  rows: AdminRecord[]
): GeoJsonResponse => {
  const sortedRows = [...rows].sort((left, right) => {
    return (parseMs(left.timestamp) || 0) - (parseMs(right.timestamp) || 0);
  });
  let previousTimestampMs: number | null = null;
  const features = sortedRows
    .map((row, index): GeoJsonResponse["features"][number] | null => {
      const lon = toNumber(row.lon ?? row.longitude);
      const lat = toNumber(row.lat ?? row.latitude);
      if (lon == null || lat == null) {
        return null;
      }
      const timestampMs = parseMs(row.timestamp);
      const gapSec =
        previousTimestampMs != null && timestampMs != null
          ? Math.max(0, Math.round((timestampMs - previousTimestampMs) / 1000))
          : 0;
      if (timestampMs != null) {
        previousTimestampMs = timestampMs;
      }
      return {
        type: "Feature" as const,
        id: getRowId(row, `point:${index}`),
        geometry: {
          type: "Point" as const,
          coordinates: [lon, lat]
        },
        properties: {
          ...row,
          accuracy_m: toNumber(row.accuracy_m),
          gap_sec: gapSec,
          kind: "point",
          point_index: row.point_index ?? index
        }
      };
    })
    .filter((feature): feature is GeoJsonResponse["features"][number] => feature != null);

  return {
    type: "FeatureCollection",
    device_id: deviceId,
    features,
    fallbackCoordinates: features.map((feature) => feature.geometry.coordinates)
  };
};

const timelineMarkers = (window: DiagnosticWindowResponse) => {
  return sourceOrder.flatMap((source) =>
    getRows(window, source).map((row, index) => {
      const range = rowRange(source, row);
      return range
        ? {
            id: getRowId(row, `${source}:${index}`),
            row,
            source,
            timeMs: range.startMs + (range.endMs - range.startMs) / 2
          }
        : null;
    })
  ).filter((item): item is {
    id: string;
    row: AdminRecord;
    source: SelectionSource;
    timeMs: number;
  } => item != null);
};

const DiagnosticTimeline = ({
  activeRange,
  data
}: {
  activeRange: TimeRange | null;
  data: DiagnosticWindowResponse;
}) => {
  const markers = timelineMarkers(data);
  const dataRange = rangeFromWindow(data);
  if (!markers.length || !dataRange) {
    return (
      <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
        <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No timeline data in the selected window</Typography>
      </Paper>
    );
  }

  const width = 980;
  const height = 280;
  const paddingX = 72;
  const top = 28;
  const rowGap = 48;
  const trackY: Record<SelectionSource, number> = {
    healthSamples: top + rowGap * 2,
    locationChunks: top + rowGap,
    locationPoints: top,
    runtimeEvents: top + rowGap * 3,
    snapshots: top + rowGap * 4
  };
  const startMs = dataRange.startMs;
  const endMs = dataRange.endMs;
  const spanMs = endMs - startMs || 1;
  const xForTime = (timeMs: number) => paddingX + ((timeMs - startMs) / spanMs) * (width - paddingX * 2);
  const overlayStart = activeRange ? Math.max(activeRange.startMs, startMs) : startMs;
  const overlayEnd = activeRange ? Math.min(activeRange.endMs, endMs) : endMs;
  const overlayX = xForTime(overlayStart);
  const overlayWidth = Math.max(2, xForTime(overlayEnd) - overlayX);

  return (
    <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
      <Stack direction="row" justifyContent="space-between" gap={1} sx={{ mb: 1 }}>
        <Typography sx={{ fontWeight: 700 }}>Unified timeline</Typography>
        <Typography sx={{ color: "text.secondary", fontSize: 12 }}>
          Highlight: {selectedRangeLabel(activeRange)}
        </Typography>
      </Stack>
      <Box component="svg" viewBox={`0 0 ${width} ${height}`} sx={{ display: "block", width: "100%" }}>
        <rect fill="#fef3c7" height={height - 58} opacity="0.75" width={overlayWidth} x={overlayX} y={12} />
        {sourceOrder.map((source) => (
          <g key={source}>
            <text x={12} y={trackY[source] + 4} fontSize="12" fill="#334155">
              {sourceLabels[source]}
            </text>
            <line x1={paddingX} x2={width - paddingX} y1={trackY[source]} y2={trackY[source]} stroke="#cbd5e1" />
          </g>
        ))}
        {markers.map((marker) => {
          const isRuntimeError =
            marker.source === "runtimeEvents" &&
            ["error", "fatal"].includes(String(marker.row.level || "").toLowerCase());
          const isRuntimeWarn =
            marker.source === "runtimeEvents" &&
            String(marker.row.level || "").toLowerCase() === "warn";
          const color = isRuntimeError ? "#b91c1c" : isRuntimeWarn ? "#ea580c" : sourceColor[marker.source];
          return (
            <circle
              cx={xForTime(marker.timeMs)}
              cy={trackY[marker.source]}
              fill={color}
              key={`${marker.source}:${marker.id}`}
              r={marker.source === "locationChunks" ? 5 : 4}
              stroke="#ffffff"
              strokeWidth="1.5"
            />
          );
        })}
        <text x={paddingX} y={height - 12} fontSize="11" fill="#64748b">
          {formatShortDateTime(startMs)}
        </text>
        <text x={width - paddingX} y={height - 12} fontSize="11" fill="#64748b" textAnchor="end">
          {formatShortDateTime(endMs)}
        </text>
      </Box>
    </Paper>
  );
};

const SelectableTable = ({
  activeRange,
  canLoadMore = false,
  columns,
  footer,
  isLoadingMore = false,
  onLoadMore,
  onRowClick,
  rows,
  selectedIds,
  selectedSource,
  source
}: {
  activeRange: TimeRange | null;
  canLoadMore?: boolean;
  columns: TableColumn[];
  footer?: ReactNode;
  isLoadingMore?: boolean;
  onLoadMore?: () => void;
  onRowClick: (
    source: SelectionSource,
    rows: AdminRecord[],
    row: AdminRecord,
    index: number,
    event: MouseEvent<HTMLTableRowElement>
  ) => void;
  rows: AdminRecord[];
  selectedIds: string[];
  selectedSource: SelectionSource | null;
  source: SelectionSource;
}) => {
  const selectedSet = selectedSource === source ? new Set(selectedIds) : new Set<string>();
  const handleScroll = (event: UIEvent<HTMLDivElement>) => {
    if (!onLoadMore || !canLoadMore || isLoadingMore) {
      return;
    }
    const target = event.currentTarget;
    const distanceToBottom = target.scrollHeight - target.scrollTop - target.clientHeight;
    if (distanceToBottom <= 96) {
      onLoadMore();
    }
  };

  if (!rows.length) {
    return <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No records</Typography>;
  }

  return (
    <Box onScroll={handleScroll} sx={{ maxHeight: 420, overflow: "auto" }}>
      <Table size="small" stickyHeader sx={{ userSelect: "none" }}>
        <TableHead>
          <TableRow>
            {columns.map((column) => (
              <TableCell key={column.key}>{column.label}</TableCell>
            ))}
          </TableRow>
        </TableHead>
        <TableBody>
          {rows.map((row, index) => {
            const id = getRowId(row, `${source}:${index}`);
            const selected = selectedSet.has(id);
            const highlighted = !selected && overlapsRange(source, row, activeRange);
            return (
              <TableRow
                hover
                key={id}
                onClick={(event) => onRowClick(source, rows, row, index, event)}
                onMouseDown={(event) => {
                  if (event.shiftKey) {
                    event.preventDefault();
                  }
                }}
                selected={selected}
                sx={{
                  cursor: "pointer",
                  ...(selected
                    ? {
                        "& .MuiTableCell-root": { fontWeight: 700 },
                        bgcolor: "rgba(37, 99, 235, 0.12)"
                      }
                    : highlighted
                      ? { bgcolor: "rgba(254, 243, 199, 0.7)" }
                      : {})
                }}
              >
                {columns.map((column) => (
                  <TableCell key={column.key}>{column.render(row)}</TableCell>
                ))}
              </TableRow>
            );
          })}
        </TableBody>
      </Table>
      {footer ? (
        <Box sx={{ p: 1, textAlign: "center" }}>
          {footer}
        </Box>
      ) : null}
    </Box>
  );
};

const Inspector = ({
  data,
  selectedRows,
  selectedSource,
  activeRange
}: {
  activeRange: TimeRange | null;
  data: DiagnosticWindowResponse;
  selectedRows: AdminRecord[];
  selectedSource: SelectionSource | null;
}) => {
  const targetRange = selectedSource && selectedRows.length
    ? rangeFromRows(selectedSource, selectedRows)
    : activeRange;
  const targetMs = targetRange
    ? targetRange.startMs + (targetRange.endMs - targetRange.startMs) / 2
    : null;
  const nearestHealth = nearestRow("healthSamples", data.healthSamples, targetMs);
  const nearestLog = nearestRow("runtimeEvents", data.runtimeEvents, targetMs);
  const nearestSnapshot = nearestRow("snapshots", data.snapshots, targetMs);

  return (
    <Stack spacing={1.5}>
      <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(150px, 1fr))" }}>
        {[
          ["Selection", selectedSource ? sourceLabels[selectedSource] : "time window"],
          ["Rows", selectedRows.length || "-"],
          ["Range", selectedRangeLabel(targetRange)],
          ["Nearest health", nearestHealth ? `${formatDateTime(nearestHealth.row.timestamp)} (${nearestHealth.deltaMin} min)` : "-"],
          ["Nearest log", nearestLog ? `${formatDateTime(nearestLog.row.t)} (${nearestLog.deltaMin} min)` : "-"],
          ["Nearest snapshot", nearestSnapshot ? `${formatDateTime(nearestSnapshot.row.recorded_at)} (${nearestSnapshot.deltaMin} min)` : "-"]
        ].map(([label, value]) => (
          <Paper key={label} variant="outlined" sx={{ borderRadius: 1, p: 1.25 }}>
            <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
            <Typography sx={{ fontSize: 13, fontWeight: 700, overflowWrap: "anywhere" }}>{value}</Typography>
          </Paper>
        ))}
      </Box>
      <JsonBlock value={selectedRows.length ? selectedRows : {
        activeRange: targetRange,
        counts: data.counts,
        nearestHealth: nearestHealth?.row || null,
        nearestLog: nearestLog?.row || null,
        nearestSnapshot: nearestSnapshot?.row || null
      }} />
    </Stack>
  );
};

const tableColumns: Record<SelectionSource, TableColumn[]> = {
  healthSamples: [
    { key: "timestamp", label: "time", render: (row) => formatDateTime(row.timestamp) },
    { key: "heart_rate", label: "HR", render: (row) => formatValue(row.heart_rate) },
    { key: "spo2", label: "SpO2", render: (row) => formatValue(row.spo2) },
    { key: "steps", label: "steps", render: (row) => formatValue(row.steps) },
    { key: "battery", label: "battery", render: (row) => row.battery == null ? "-" : `${row.battery}%` },
    { key: "source", label: "source", render: (row) => formatValue(row.source) },
    { key: "adapter", label: "adapter", render: (row) => formatValue(row.source_adapter_id) },
    { key: "device", label: "device", render: (row) => formatValue(row.source_device_label || row.source_device_id) },
    { key: "chunk", label: "chunk", render: (row) => formatValue(row.chunk_id) }
  ],
  locationChunks: [
    { key: "recorded_start_at", label: "start", render: (row) => formatDateTime(row.recorded_start_at) },
    { key: "recorded_end_at", label: "end", render: (row) => formatDateTime(row.recorded_end_at) },
    { key: "point_count", label: "points", render: (row) => formatValue(row.point_count) },
    { key: "max_accuracy_m", label: "max accuracy", render: (row) => row.max_accuracy_m == null ? "-" : `${row.max_accuracy_m} m` },
    { key: "adapter", label: "adapter", render: (row) => formatValue(row.source_adapter_id) },
    { key: "device", label: "device", render: (row) => formatValue(row.source_device_label || row.device_id) },
    { key: "app", label: "app", render: (row) => formatValue(row.source_app_version) },
    { key: "chunk", label: "chunk", render: (row) => formatValue(row.id) }
  ],
  locationPoints: [
    { key: "timestamp", label: "time", render: (row) => formatDateTime(row.timestamp) },
    { key: "lat", label: "lat", render: (row) => toNumber(row.lat) == null ? "-" : toNumber(row.lat)!.toFixed(6) },
    { key: "lon", label: "lon", render: (row) => toNumber(row.lon) == null ? "-" : toNumber(row.lon)!.toFixed(6) },
    { key: "accuracy", label: "accuracy", render: (row) => row.accuracy_m == null ? "-" : `${row.accuracy_m} m` },
    { key: "provider", label: "provider", render: (row) => formatValue(row.provider) },
    { key: "adapter", label: "adapter", render: (row) => formatValue(row.source_adapter_id) },
    { key: "linked_device", label: "linked", render: (row) => formatValue(row.linked_device_id || row.local_device_id) },
    { key: "device", label: "device", render: (row) => formatValue(row.source_device_label || row.source_device_id) },
    { key: "chunk", label: "chunk", render: (row) => formatValue(row.chunk_id) }
  ],
  runtimeEvents: [
    { key: "t", label: "time", render: (row) => formatDateTime(row.t) },
    { key: "level", label: "level", render: (row) => formatValue(row.level) },
    { key: "scope", label: "scope", render: (row) => formatValue(row.scope) },
    { key: "app", label: "app", render: (row) => formatValue(row.source_app_version) },
    { key: "tags", label: "tags", render: (row) => (row.tags || []).join(", ") || "-" },
    { key: "operation", label: "operation", render: (row) => formatValue(row.operation) },
    { key: "stage", label: "stage", render: (row) => formatValue(row.stage) },
    { key: "result", label: "result", render: (row) => formatValue(row.result) },
    { key: "message", label: "message", render: (row) => formatValue(row.message) }
  ],
  snapshots: [
    { key: "recorded_at", label: "time", render: (row) => formatDateTime(row.recorded_at) },
    { key: "device", label: "device", render: (row) => formatValue(row.source_device_label || row.device_id) },
    { key: "app_state", label: "app", render: (row) => formatValue(row.app_state) },
    { key: "permission_state", label: "permissions", render: (row) => formatValue(row.permission_state) },
    { key: "health_connect_state", label: "health", render: (row) => formatValue(row.health_connect_state) },
    { key: "snapshot", label: "snapshot", render: (row) => formatValue(row.id) }
  ]
};

export const DeviceDiagnosticsTool = ({
  deviceDataQuery,
  deviceId,
  deviceScope
}: {
  deviceDataQuery: string;
  deviceId: string;
  deviceScope: DeviceScopeMode;
}) => {
  const notify = useNotify();
  const [data, setData] = useState<DiagnosticWindowResponse>(emptyWindow);
  const [isLoading, setIsLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [timeInitialized, setTimeInitialized] = useState(false);
  const [timeFrom, setTimeFrom] = useState("");
  const [timeTo, setTimeTo] = useState("");
  const [logLevel, setLogLevel] = useState("");
  const [logScope, setLogScope] = useState("");
  const [logTag, setLogTag] = useState("");
  const [textSearch, setTextSearch] = useState("");
  const [operation, setOperation] = useState("");
  const [stage, setStage] = useState("");
  const [result, setResult] = useState("");
  const [viewMode, setViewMode] = useState<"map" | "timeline">("map");
  const [activeTab, setActiveTab] = useState<SelectionSource>("locationPoints");
  const [selectedSource, setSelectedSource] = useState<SelectionSource | null>(null);
  const [selectedIds, setSelectedIds] = useState<string[]>([]);
  const [lastSelectedIndex, setLastSelectedIndex] = useState<number | null>(null);
  const [runtimeEventsPage, setRuntimeEventsPage] = useState(1);
  const [isRuntimeEventsLoadingMore, setIsRuntimeEventsLoadingMore] = useState(false);

  const query = useMemo(
    () => buildQuery(deviceDataQuery, {
      eventScope: logScope,
      from: timeFrom,
      level: logLevel,
      operation,
      result,
      stage,
      tag: logTag,
      text: textSearch,
      to: timeTo
    }),
    [deviceDataQuery, logLevel, logScope, logTag, operation, result, stage, textSearch, timeFrom, timeTo]
  );
  const url = deviceId
    ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/diagnostic-window?${query}`
    : null;

  useEffect(() => {
    if (!url) {
      setData(emptyWindow);
      return;
    }

    let active = true;
    setIsLoading(true);
    setError(null);
    adminHttpClient(url)
      .then(({ json }) => {
        if (active) {
          setData(json as DiagnosticWindowResponse);
          setRuntimeEventsPage(1);
          setIsRuntimeEventsLoadingMore(false);
        }
      })
      .catch((loadError) => {
        if (!active) {
          return;
        }
        const message = loadError?.message || "Failed to load diagnostic window";
        setError(message);
        notify(message, { type: "warning" });
      })
      .finally(() => {
        if (active) {
          setIsLoading(false);
        }
      });

    return () => {
      active = false;
    };
  }, [notify, url]);

  useEffect(() => {
    setSelectedSource(null);
    setSelectedIds([]);
    setLastSelectedIndex(null);
    setRuntimeEventsPage(1);
    setIsRuntimeEventsLoadingMore(false);
  }, [deviceDataQuery, deviceId, logLevel, logScope, logTag, operation, result, stage, textSearch, timeFrom, timeTo]);

  const loadedRange = useMemo(() => rangeFromWindow(data), [data]);
  useEffect(() => {
    if (!timeInitialized && loadedRange) {
      setTimeFrom(toDateTimeInputValue(loadedRange.startMs));
      setTimeTo(toDateTimeInputValue(loadedRange.endMs));
      setTimeInitialized(true);
    }
  }, [loadedRange, timeInitialized]);

  const inputRange = useMemo(() => {
    const fromMs = parseMs(inputToIso(timeFrom));
    const toMs = parseMs(inputToIso(timeTo));
    if (fromMs == null || toMs == null) {
      return loadedRange;
    }
    return {
      startMs: Math.min(fromMs, toMs),
      endMs: Math.max(fromMs, toMs)
    };
  }, [loadedRange, timeFrom, timeTo]);

  const selectedRows = useMemo(() => {
    if (!selectedSource) {
      return [];
    }
    const selectedSet = new Set(selectedIds);
    return getRows(data, selectedSource).filter((row, index) =>
      selectedSet.has(getRowId(row, `${selectedSource}:${index}`))
    );
  }, [data, selectedIds, selectedSource]);
  const selectedRange = selectedSource ? rangeFromRows(selectedSource, selectedRows) : null;
  const activeRange = selectedRange || inputRange;
  const runtimeEventsTotal = data.runtimeEventsTotal ?? data.runtimeEvents.length;
  const canLoadMoreRuntimeEvents = data.runtimeEvents.length < runtimeEventsTotal;

  const loadMoreRuntimeEvents = useCallback(() => {
    if (!deviceId || !canLoadMoreRuntimeEvents || isRuntimeEventsLoadingMore) {
      return;
    }

    const nextPage = runtimeEventsPage + 1;
    const runtimeQuery = buildRuntimeEventsQuery(query, nextPage);
    setIsRuntimeEventsLoadingMore(true);
    adminHttpClient(`${adminApiUrl}/devices/${encodeURIComponent(deviceId)}/runtime-events?${runtimeQuery}`)
      .then(({ json }) => {
        const response = json as RuntimeEventsResponse;
        const nextRows = Array.isArray(response.data) ? response.data : [];
        setData((current) => {
          const existingIds = new Set(current.runtimeEvents.map((row) => String(row.id || "")));
          const appendedRows = nextRows.filter((row) => !existingIds.has(String(row.id || "")));
          const runtimeEvents = [...current.runtimeEvents, ...appendedRows];
          return {
            ...current,
            runtimeEvents,
            runtimeEventsTotal: Number(response.total ?? current.runtimeEventsTotal ?? runtimeEvents.length),
            counts: {
              ...(current.counts || {}),
              runtimeEvents: runtimeEvents.length
            }
          };
        });
        setRuntimeEventsPage(nextPage);
      })
      .catch((loadError) => {
        const message = loadError?.message || "Failed to load more runtime events";
        notify(message, { type: "warning" });
      })
      .finally(() => {
        setIsRuntimeEventsLoadingMore(false);
      });
  }, [
    canLoadMoreRuntimeEvents,
    deviceId,
    isRuntimeEventsLoadingMore,
    notify,
    query,
    runtimeEventsPage
  ]);

  const visibleLocationPoints = useMemo(() => {
    if (selectedSource === "locationPoints" && selectedRows.length) {
      return selectedRows;
    }
    if (selectedSource === "locationChunks" && selectedRows.length) {
      const chunkIds = new Set(selectedRows.map((row) => String(row.id)));
      return data.locationPoints.filter((point) => chunkIds.has(String(point.chunk_id)));
    }
    return data.locationPoints.filter((point) => overlapsRange("locationPoints", point, activeRange));
  }, [activeRange, data.locationPoints, selectedRows, selectedSource]);
  const visibleHealthSamples = useMemo(
    () => data.healthSamples.filter((point) => overlapsRange("healthSamples", point, activeRange)),
    [activeRange, data.healthSamples]
  );
  const mapGeojson = useMemo(
    () => geojsonFromPoints(deviceId, visibleLocationPoints),
    [deviceId, visibleLocationPoints]
  );
  const rowsForActiveTab = getRows(data, activeTab);

  const counts = {
    healthSamples: data.healthSamples.length,
    locationChunks: data.locationChunks.length,
    locationPoints: data.locationPoints.length,
    runtimeEvents: data.runtimeEvents.length,
    snapshots: data.snapshots.length
  };

  const handleRowClick = (
    source: SelectionSource,
    rows: AdminRecord[],
    row: AdminRecord,
    index: number,
    event: MouseEvent<HTMLTableRowElement>
  ) => {
    event.preventDefault();
    const id = getRowId(row, `${source}:${index}`);
    setActiveTab(source);
    setSelectedSource(source);

    if (source !== selectedSource) {
      setSelectedIds([id]);
      setLastSelectedIndex(index);
      return;
    }

    if (event.shiftKey && lastSelectedIndex != null) {
      const start = Math.min(lastSelectedIndex, index);
      const end = Math.max(lastSelectedIndex, index);
      setSelectedIds(rows.slice(start, end + 1).map((item, itemIndex) =>
        getRowId(item, `${source}:${start + itemIndex}`)
      ));
      setLastSelectedIndex(index);
      return;
    }

    if (event.metaKey || event.ctrlKey) {
      setSelectedIds((current) =>
        current.includes(id)
          ? current.filter((item) => item !== id)
          : [...current, id]
      );
      setLastSelectedIndex(index);
      return;
    }

    setSelectedIds([id]);
    setLastSelectedIndex(index);
  };

  const clearSelection = () => {
    setSelectedSource(null);
    setSelectedIds([]);
    setLastSelectedIndex(null);
  };

  const applyLoadedRange = () => {
    if (!loadedRange) {
      return;
    }
    setTimeFrom(toDateTimeInputValue(loadedRange.startMs));
    setTimeTo(toDateTimeInputValue(loadedRange.endMs));
  };

  return (
    <Stack spacing={1.5}>
      <Stack direction="row" flexWrap="wrap" gap={1}>
        <Chip label={`Scope: ${deviceScope}`} size="small" />
        {sourceOrder.map((source) => (
          <Chip
            key={source}
            label={`${sourceLabels[source]}: ${counts[source]}`}
            size="small"
            sx={{ borderColor: sourceColor[source], color: sourceColor[source] }}
            variant="outlined"
          />
        ))}
        {data.runtimeEventsTotal != null && data.runtimeEventsTotal > data.runtimeEvents.length ? (
          <Chip color="warning" label={`Runtime events shown: ${data.runtimeEvents.length}/${data.runtimeEventsTotal}`} size="small" />
        ) : null}
      </Stack>

      <Box sx={{ display: "grid", gap: 1.25, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
        <TextField
          InputLabelProps={{ shrink: true }}
          label="From"
          onChange={(event) => {
            setTimeFrom(event.target.value);
            setTimeInitialized(true);
          }}
          size="small"
          type="datetime-local"
          value={timeFrom}
        />
        <TextField
          InputLabelProps={{ shrink: true }}
          label="To"
          onChange={(event) => {
            setTimeTo(event.target.value);
            setTimeInitialized(true);
          }}
          size="small"
          type="datetime-local"
          value={timeTo}
        />
        <FormControl size="small">
          <InputLabel id="diag-level-label">Log level</InputLabel>
          <Select
            label="Log level"
            labelId="diag-level-label"
            onChange={(event) => setLogLevel(String(event.target.value))}
            value={logLevel}
          >
            <MenuItem value="">All levels</MenuItem>
            {["debug", "info", "warn", "error", "fatal"].map((level) => (
              <MenuItem key={level} value={level}>{level}</MenuItem>
            ))}
          </Select>
        </FormControl>
        <TextField label="Log scope" onChange={(event) => setLogScope(event.target.value)} size="small" value={logScope} />
        <TextField label="Log tags" onChange={(event) => setLogTag(event.target.value)} size="small" value={logTag} />
        <TextField label="Text search" onChange={(event) => setTextSearch(event.target.value)} size="small" value={textSearch} />
        <TextField label="Operation" onChange={(event) => setOperation(event.target.value)} size="small" value={operation} />
        <TextField label="Stage" onChange={(event) => setStage(event.target.value)} size="small" value={stage} />
        <TextField label="Result" onChange={(event) => setResult(event.target.value)} size="small" value={result} />
      </Box>

      <Stack direction="row" flexWrap="wrap" gap={1}>
        <Button onClick={() => setViewMode("map")} size="small" variant={viewMode === "map" ? "contained" : "outlined"}>
          Map
        </Button>
        <Button onClick={() => setViewMode("timeline")} size="small" variant={viewMode === "timeline" ? "contained" : "outlined"}>
          Timeline
        </Button>
        <Button disabled={!loadedRange} onClick={applyLoadedRange} size="small" variant="outlined">
          Loaded span
        </Button>
        <Button disabled={!selectedSource} onClick={clearSelection} size="small" variant="outlined">
          Clear selection
        </Button>
        <Typography sx={{ alignSelf: "center", color: "text.secondary", fontSize: 13 }}>
          Highlight range: {selectedRangeLabel(activeRange)}
        </Typography>
      </Stack>

      {error ? (
        <Typography sx={{ color: "error.main", fontSize: 14 }}>{error}</Typography>
      ) : null}
      {isLoading ? <Loading /> : null}

      {viewMode === "map" ? (
        <DeviceTrackMap
          gapThresholdMinutes={5}
          geojson={mapGeojson}
          healthPoints={healthChartPoints(visibleHealthSamples)}
          hrWindowMinutes={2}
        />
      ) : (
        <DiagnosticTimeline activeRange={activeRange} data={data} />
      )}

      <Tabs
        onChange={(_, value) => setActiveTab(value)}
        value={activeTab}
        variant="scrollable"
      >
        {sourceOrder.map((source) => (
          <Tab
            key={source}
            label={`${sourceLabels[source]} (${counts[source]})`}
            value={source}
          />
        ))}
      </Tabs>

      <SelectableTable
        activeRange={activeRange}
        canLoadMore={activeTab === "runtimeEvents" && canLoadMoreRuntimeEvents}
        columns={tableColumns[activeTab]}
        footer={activeTab === "runtimeEvents" ? (
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>
            {isRuntimeEventsLoadingMore
              ? "Loading runtime events..."
              : `Runtime events loaded: ${data.runtimeEvents.length}/${runtimeEventsTotal}`}
          </Typography>
        ) : undefined}
        isLoadingMore={activeTab === "runtimeEvents" && isRuntimeEventsLoadingMore}
        onLoadMore={activeTab === "runtimeEvents" ? loadMoreRuntimeEvents : undefined}
        onRowClick={handleRowClick}
        rows={rowsForActiveTab}
        selectedIds={selectedIds}
        selectedSource={selectedSource}
        source={activeTab}
      />

      <Inspector
        activeRange={activeRange}
        data={data}
        selectedRows={selectedRows}
        selectedSource={selectedSource}
      />
    </Stack>
  );
};
