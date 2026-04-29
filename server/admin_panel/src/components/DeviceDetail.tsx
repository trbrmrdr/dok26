import { useEffect, useMemo, useState } from "react";
import type { ReactNode } from "react";
import {
  Box,
  Button,
  FormControl,
  InputLabel,
  MenuItem,
  Paper,
  Select,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow,
  Typography
} from "@mui/material";
import { Loading, Title, useNotify, useRedirect } from "react-admin";
import { useParams } from "react-router-dom";
import { adminApiUrl, adminHttpClient } from "../utils/adminApi";
import { JsonBlock, formatJsonText } from "./JsonBlock";

type AdminRecord = Record<string, any>;

interface DeviceDetailResponse {
  id: string;
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
  counts: Record<string, number>;
  recent: {
    locationChunks: AdminRecord[];
    healthChunks: AdminRecord[];
    runtimeLogChunks: AdminRecord[];
    snapshots: AdminRecord[];
  };
}

interface ChartPoint {
  id?: string;
  timestamp: string;
  [key: string]: string | number | null | undefined;
}

interface ChartResponse {
  points: ChartPoint[];
}

type GeoGeometry =
  | { type: "LineString"; coordinates: number[][] }
  | { type: "Point"; coordinates: number[] }
  | null;

interface GeoFeature {
  id?: string;
  geometry: GeoGeometry;
  properties?: AdminRecord;
}

interface GeoJsonResponse {
  type: "FeatureCollection";
  device_id: string;
  features: GeoFeature[];
  fallbackCoordinates: number[][];
}

const useAdminFetch = <T,>(url: string | null) => {
  const notify = useNotify();
  const [data, setData] = useState<T | null>(null);
  const [isLoading, setIsLoading] = useState(Boolean(url));
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!url) {
      setData(null);
      setIsLoading(false);
      return;
    }

    let active = true;
    setIsLoading(true);
    setError(null);

    adminHttpClient(url)
      .then(({ json }) => {
        if (active) {
          setData(json as T);
        }
      })
      .catch((loadError) => {
        if (!active) {
          return;
        }
        const message = loadError?.message || "Failed to load data";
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

  return { data, isLoading, error };
};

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

const formatValue = (value: unknown): string => {
  if (value == null || value === "") {
    return "-";
  }
  if (typeof value === "object") {
    return formatJsonText(value);
  }
  return String(value);
};

const Section = ({
  title,
  children
}: {
  title: string;
  children: ReactNode;
}) => {
  return (
    <Paper variant="outlined" sx={{ borderRadius: 1, p: 2 }}>
      <Typography component="h2" sx={{ fontSize: 18, fontWeight: 700, mb: 1.5 }}>
        {title}
      </Typography>
      {children}
    </Paper>
  );
};

const MetricTiles = ({ counts }: { counts: Record<string, number> }) => {
  const items = [
    ["Location chunks", counts.location_chunks || 0],
    ["Health chunks", counts.health_chunks || 0],
    ["Runtime log chunks", counts.runtime_log_chunks || 0],
    ["Snapshots", counts.device_snapshots || 0]
  ];

  return (
    <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(160px, 1fr))" }}>
      {items.map(([label, value]) => (
        <Paper key={label} variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 26, fontWeight: 700 }}>{value}</Typography>
        </Paper>
      ))}
    </Box>
  );
};

const DeviceSummary = ({ device, diagnostics, mapLatest }: {
  device: AdminRecord;
  diagnostics: AdminRecord | null;
  mapLatest: AdminRecord | null;
}) => {
  const fields = [
    ["Device ID", device.id],
    ["Owner", device.owner_display_name || device.owner_user_id],
    ["Stable key", device.stable_device_key],
    ["Kind", device.device_kind],
    ["Platform", device.platform],
    ["Vendor", device.vendor],
    ["Model", device.model],
    ["OS", device.os_version],
    ["App version", device.app_version],
    ["Status", device.status],
    ["Last seen", formatDateTime(device.last_seen_at)],
    ["Last location", formatDateTime(device.last_location_at || mapLatest?.latest_location_at)],
    ["Last health", formatDateTime(device.last_health_at || diagnostics?.latest_health_at)],
    ["Last log", formatDateTime(device.last_log_at || diagnostics?.latest_log_at)]
  ];

  return (
    <Box sx={{ display: "grid", gap: 1, gridTemplateColumns: "repeat(auto-fit, minmax(220px, 1fr))" }}>
      {fields.map(([label, value]) => (
        <Box key={label} sx={{ minWidth: 0 }}>
          <Typography sx={{ color: "text.secondary", fontSize: 12 }}>{label}</Typography>
          <Typography sx={{ fontSize: 14, overflowWrap: "anywhere" }}>{formatValue(value)}</Typography>
        </Box>
      ))}
    </Box>
  );
};

const toNumber = (value: unknown): number | null => {
  if (value == null || value === "") {
    return null;
  }
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : null;
};

const LineChart = ({
  title,
  points,
  series
}: {
  title: string;
  points: ChartPoint[];
  series: Array<{ key: string; label: string; color: string }>;
}) => {
  const width = 720;
  const height = 220;
  const padding = 34;
  const drawableWidth = width - padding * 2;
  const drawableHeight = height - padding * 2;
  const numericValues = points.flatMap((point) =>
    series
      .map(({ key }) => toNumber(point[key]))
      .filter((value): value is number => value != null)
  );

  if (points.length === 0 || numericValues.length === 0) {
    return (
      <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
        <Typography sx={{ fontWeight: 700, mb: 1 }}>{title}</Typography>
        <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No points</Typography>
      </Paper>
    );
  }

  const minValue = Math.min(...numericValues);
  const maxValue = Math.max(...numericValues);
  const valueRange = maxValue - minValue || 1;
  const xForIndex = (index: number) =>
    padding + (points.length <= 1 ? drawableWidth / 2 : (index / (points.length - 1)) * drawableWidth);
  const yForValue = (value: number) =>
    padding + drawableHeight - ((value - minValue) / valueRange) * drawableHeight;

  return (
    <Paper variant="outlined" sx={{ borderRadius: 1, p: 1.5 }}>
      <Typography sx={{ fontWeight: 700, mb: 1 }}>{title}</Typography>
      <Box component="svg" viewBox={`0 0 ${width} ${height}`} sx={{ display: "block", width: "100%" }}>
        <line x1={padding} x2={width - padding} y1={height - padding} y2={height - padding} stroke="#d1d5db" />
        <line x1={padding} x2={padding} y1={padding} y2={height - padding} stroke="#d1d5db" />
        <text x={padding} y={22} fontSize="12" fill="#4b5563">
          {maxValue.toFixed(1)}
        </text>
        <text x={padding} y={height - 8} fontSize="12" fill="#4b5563">
          {minValue.toFixed(1)}
        </text>
        {series.map(({ key, color }) => {
          const coordinates = points
            .map((point, index) => {
              const value = toNumber(point[key]);
              return value == null ? null : `${xForIndex(index)},${yForValue(value)}`;
            })
            .filter(Boolean)
            .join(" ");
          return (
            <polyline
              key={key}
              fill="none"
              points={coordinates}
              stroke={color}
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth="2.5"
            />
          );
        })}
      </Box>
      <Stack direction="row" flexWrap="wrap" gap={1.5}>
        {series.map(({ key, label, color }) => (
          <Stack key={key} direction="row" alignItems="center" gap={0.75}>
            <Box sx={{ bgcolor: color, borderRadius: 0.5, height: 10, width: 10 }} />
            <Typography sx={{ fontSize: 12 }}>{label}</Typography>
          </Stack>
        ))}
      </Stack>
    </Paper>
  );
};

const coordinatesFromGeometry = (geometry: GeoGeometry): number[][] => {
  if (!geometry) {
    return [];
  }
  if (geometry.type === "Point") {
    return [geometry.coordinates];
  }
  return geometry.coordinates;
};

const FallbackMap = ({ geojson }: { geojson: GeoJsonResponse | null }) => {
  const featureCoordinates = geojson?.features.flatMap((feature) => coordinatesFromGeometry(feature.geometry)) || [];
  const coordinates = geojson?.fallbackCoordinates?.length
    ? geojson.fallbackCoordinates
    : featureCoordinates;

  if (!coordinates.length) {
    return <JsonBlock value={geojson || { features: [] }} />;
  }

  const lons = coordinates.map((coordinate) => coordinate[0]);
  const lats = coordinates.map((coordinate) => coordinate[1]);
  const minLon = Math.min(...lons);
  const maxLon = Math.max(...lons);
  const minLat = Math.min(...lats);
  const maxLat = Math.max(...lats);
  const lonRange = maxLon - minLon || 1;
  const latRange = maxLat - minLat || 1;
  const width = 720;
  const height = 320;
  const padding = 22;
  const project = ([lon, lat]: number[]) => {
    const x = padding + ((lon - minLon) / lonRange) * (width - padding * 2);
    const y = padding + (1 - (lat - minLat) / latRange) * (height - padding * 2);
    return `${x},${y}`;
  };

  return (
    <Box>
      <Box
        component="svg"
        viewBox={`0 0 ${width} ${height}`}
        sx={{ bgcolor: "#f8fafc", border: "1px solid #cbd5e1", borderRadius: 1, display: "block", width: "100%" }}
      >
        {geojson?.features.map((feature, index) => {
          const projected = coordinatesFromGeometry(feature.geometry).map(project);
          if (projected.length === 1) {
            const [cx, cy] = projected[0].split(",").map(Number);
            return <circle key={feature.id || index} cx={cx} cy={cy} fill="#2563eb" r="5" />;
          }
          return (
            <polyline
              key={feature.id || index}
              fill="none"
              points={projected.join(" ")}
              stroke={index === 0 ? "#dc2626" : "#2563eb"}
              strokeLinecap="round"
              strokeLinejoin="round"
              strokeWidth={index === 0 ? 3 : 2}
            />
          );
        })}
      </Box>
      <Typography sx={{ color: "text.secondary", fontSize: 12, mt: 1 }}>
        {coordinates.length} coordinates, {minLat.toFixed(6)}:{minLon.toFixed(6)} to{" "}
        {maxLat.toFixed(6)}:{maxLon.toFixed(6)}
      </Typography>
    </Box>
  );
};

const RecentTable = ({
  rows,
  columns,
  selectedId,
  onSelect
}: {
  rows: AdminRecord[];
  columns: string[];
  selectedId?: string;
  onSelect?: (id: string) => void;
}) => {
  if (!rows.length) {
    return <Typography sx={{ color: "text.secondary", fontSize: 14 }}>No records</Typography>;
  }

  return (
    <Box sx={{ overflowX: "auto" }}>
      <Table size="small">
        <TableHead>
          <TableRow>
            {columns.map((column) => (
              <TableCell key={column}>{column}</TableCell>
            ))}
          </TableRow>
        </TableHead>
        <TableBody>
          {rows.map((row) => (
            <TableRow
              hover={Boolean(onSelect)}
              key={row.id}
              onClick={() => onSelect?.(row.id)}
              selected={row.id === selectedId}
              sx={{ cursor: onSelect ? "pointer" : "default" }}
            >
              {columns.map((column) => (
                <TableCell key={column}>{column.includes("_at") ? formatDateTime(row[column]) : formatValue(row[column])}</TableCell>
              ))}
            </TableRow>
          ))}
        </TableBody>
      </Table>
    </Box>
  );
};

export const DeviceShow = () => {
  const { id } = useParams();
  const redirect = useRedirect();
  const deviceId = id ? decodeURIComponent(id) : "";
  const detailUrl = deviceId ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}` : null;
  const healthUrl = deviceId
    ? `${adminApiUrl}/charts/devices/${encodeURIComponent(deviceId)}/health?limit=500`
    : null;
  const locationUrl = deviceId
    ? `${adminApiUrl}/charts/devices/${encodeURIComponent(deviceId)}/location-volume?limit=240`
    : null;
  const detail = useAdminFetch<DeviceDetailResponse>(detailUrl);
  const health = useAdminFetch<ChartResponse>(healthUrl);
  const location = useAdminFetch<ChartResponse>(locationUrl);
  const [selectedChunkId, setSelectedChunkId] = useState("");

  useEffect(() => {
    const firstChunkId = detail.data?.recent.locationChunks[0]?.id;
    if (!selectedChunkId && firstChunkId) {
      setSelectedChunkId(firstChunkId);
    }
  }, [detail.data, selectedChunkId]);

  const mapUrl = useMemo(() => {
    if (!deviceId) {
      return null;
    }
    const query = selectedChunkId
      ? `chunkId=${encodeURIComponent(selectedChunkId)}`
      : "limit=20";
    return `${adminApiUrl}/map/devices/${encodeURIComponent(deviceId)}/location-geojson?${query}`;
  }, [deviceId, selectedChunkId]);
  const map = useAdminFetch<GeoJsonResponse>(mapUrl);

  if (detail.isLoading) {
    return <Loading />;
  }

  if (detail.error || !detail.data) {
    return <Box sx={{ p: 2 }}>{detail.error || "Device not found"}</Box>;
  }

  const deviceLabel =
    detail.data.device.label ||
    [detail.data.device.vendor, detail.data.device.model].filter(Boolean).join(" ") ||
    deviceId;

  return (
    <Box sx={{ display: "grid", gap: 2, p: 2 }}>
      <Title title={`Device ${deviceLabel}`} />
      <Stack direction="row" justifyContent="space-between" spacing={2}>
        <Box>
          <Typography component="h1" sx={{ fontSize: 24, fontWeight: 800 }}>
            {deviceLabel}
          </Typography>
          <Typography sx={{ color: "text.secondary", overflowWrap: "anywhere" }}>
            {deviceId}
          </Typography>
        </Box>
        <Button variant="outlined" onClick={() => redirect("edit", "devices", deviceId)}>
          Edit
        </Button>
      </Stack>

      <MetricTiles counts={detail.data.counts} />

      <Section title="Device">
        <DeviceSummary
          device={detail.data.device}
          diagnostics={detail.data.diagnostics}
          mapLatest={detail.data.mapLatest}
        />
      </Section>

      <Box sx={{ display: "grid", gap: 2, gridTemplateColumns: "repeat(auto-fit, minmax(320px, 1fr))" }}>
        <LineChart
          title="Heart rate"
          points={health.data?.points || []}
          series={[{ key: "heart_rate", label: "HR", color: "#dc2626" }]}
        />
        <LineChart
          title="SpO2"
          points={health.data?.points || []}
          series={[{ key: "spo2", label: "SpO2", color: "#2563eb" }]}
        />
        <LineChart
          title="Steps"
          points={health.data?.points || []}
          series={[{ key: "steps", label: "Steps", color: "#16a34a" }]}
        />
        <LineChart
          title="Battery"
          points={health.data?.points || []}
          series={[{ key: "battery", label: "Battery", color: "#ca8a04" }]}
        />
        <LineChart
          title="GPS points"
          points={location.data?.points || []}
          series={[{ key: "point_count", label: "Points", color: "#7c3aed" }]}
        />
        <LineChart
          title="GPS accuracy"
          points={location.data?.points || []}
          series={[
            { key: "min_accuracy_m", label: "Min accuracy", color: "#0891b2" },
            { key: "max_accuracy_m", label: "Max accuracy", color: "#ea580c" }
          ]}
        />
      </Box>

      <Section title="GPS map">
        <Stack spacing={1.5}>
          <FormControl size="small" sx={{ maxWidth: 420 }}>
            <InputLabel id="location-chunk-label">Location chunk</InputLabel>
            <Select
              label="Location chunk"
              labelId="location-chunk-label"
              onChange={(event) => setSelectedChunkId(event.target.value)}
              value={selectedChunkId}
            >
              {detail.data.recent.locationChunks.map((chunk) => (
                <MenuItem key={chunk.id} value={chunk.id}>
                  {formatDateTime(chunk.recorded_end_at)} - {chunk.point_count} points
                </MenuItem>
              ))}
            </Select>
          </FormControl>
          {map.isLoading ? <Loading /> : <FallbackMap geojson={map.data} />}
        </Stack>
      </Section>

      <Section title="Location chunks">
        <RecentTable
          columns={["id", "chunk_key", "recorded_start_at", "recorded_end_at", "point_count", "max_accuracy_m"]}
          onSelect={setSelectedChunkId}
          rows={detail.data.recent.locationChunks}
          selectedId={selectedChunkId}
        />
      </Section>

      <Section title="Health chunks">
        <RecentTable
          columns={["id", "chunk_key", "recorded_start_at", "recorded_end_at", "sample_count"]}
          rows={detail.data.recent.healthChunks}
        />
      </Section>

      <Section title="Runtime logs">
        <RecentTable
          columns={["id", "chunk_key", "recorded_start_at", "recorded_end_at", "event_count", "max_level"]}
          rows={detail.data.recent.runtimeLogChunks}
        />
      </Section>

      <Section title="Snapshots">
        <RecentTable
          columns={["id", "snapshot_key", "recorded_at", "created_at"]}
          rows={detail.data.recent.snapshots}
        />
      </Section>

      <Section title="Raw JSON">
        <JsonBlock value={detail.data} />
      </Section>
    </Box>
  );
};
