import {
  Box,
  Button,
  FormControl,
  InputLabel,
  MenuItem,
  Select,
  Stack,
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableRow
} from "@mui/material";
import type { AdminRecord, DeviceScopeMode } from "./types";
import { deviceRecordLabel, formatDateTime } from "./utils";

export const DataScopeSection = ({
  appVersionFilter,
  appVersionOptions,
  deviceScope,
  packageNameFilter,
  packageNameOptions,
  scopedDevices,
  setAppVersionFilter,
  setDeviceScope,
  setPackageNameFilter,
  setSourceDeviceIdFilter,
  setStatusFilter,
  sourceDeviceIdFilter,
  statusFilter,
  statusOptions
}: {
  appVersionFilter: string;
  appVersionOptions: string[];
  deviceScope: DeviceScopeMode;
  packageNameFilter: string;
  packageNameOptions: string[];
  scopedDevices: AdminRecord[];
  setAppVersionFilter: (value: string) => void;
  setDeviceScope: (value: DeviceScopeMode) => void;
  setPackageNameFilter: (value: string) => void;
  setSourceDeviceIdFilter: (value: string) => void;
  setStatusFilter: (value: string) => void;
  sourceDeviceIdFilter: string;
  statusFilter: string;
  statusOptions: string[];
}) => {
  return (
    <Stack spacing={1.5}>
      <Stack direction="row" flexWrap="wrap" gap={1}>
        {([
          ["single", "Only this device"],
          ["linked", "Linked phone"],
          ["owner", "Whole owner"]
        ] as Array<[DeviceScopeMode, string]>).map(([scope, label]) => (
          <Button
            key={scope}
            onClick={() => setDeviceScope(scope)}
            size="small"
            variant={deviceScope === scope ? "contained" : "outlined"}
          >
            {label}
          </Button>
        ))}
      </Stack>

      <Box sx={{ display: "grid", gap: 1.5, gridTemplateColumns: "repeat(auto-fit, minmax(180px, 1fr))" }}>
        <FormControl size="small">
          <InputLabel id="device-data-select-label">Device record</InputLabel>
          <Select
            label="Device record"
            labelId="device-data-select-label"
            onChange={(event) => setSourceDeviceIdFilter(String(event.target.value))}
            value={sourceDeviceIdFilter}
          >
            <MenuItem value="">All included devices</MenuItem>
            {scopedDevices.map((device) => (
              <MenuItem key={device.id} value={String(device.id)}>
                {deviceRecordLabel(device)}
              </MenuItem>
            ))}
          </Select>
        </FormControl>
        <FormControl size="small">
          <InputLabel id="app-version-select-label">App version</InputLabel>
          <Select
            label="App version"
            labelId="app-version-select-label"
            onChange={(event) => setAppVersionFilter(String(event.target.value))}
            value={appVersionFilter}
          >
            <MenuItem value="">All app versions</MenuItem>
            {appVersionOptions.map((value) => (
              <MenuItem key={value} value={value}>
                {value}
              </MenuItem>
            ))}
          </Select>
        </FormControl>
        <FormControl size="small">
          <InputLabel id="package-select-label">Package</InputLabel>
          <Select
            label="Package"
            labelId="package-select-label"
            onChange={(event) => setPackageNameFilter(String(event.target.value))}
            value={packageNameFilter}
          >
            <MenuItem value="">All packages</MenuItem>
            {packageNameOptions.map((value) => (
              <MenuItem key={value} value={value}>
                {value}
              </MenuItem>
            ))}
          </Select>
        </FormControl>
        <FormControl size="small">
          <InputLabel id="status-select-label">Status</InputLabel>
          <Select
            label="Status"
            labelId="status-select-label"
            onChange={(event) => setStatusFilter(String(event.target.value))}
            value={statusFilter}
          >
            <MenuItem value="">All statuses</MenuItem>
            {statusOptions.map((value) => (
              <MenuItem key={value} value={value}>
                {value}
              </MenuItem>
            ))}
          </Select>
        </FormControl>
      </Box>

      <Box sx={{ maxHeight: 260, overflow: "auto" }}>
        <Table size="small" stickyHeader>
          <TableHead>
            <TableRow>
              {["use", "device", "app", "package", "status", "last_seen"].map((column) => (
                <TableCell key={column}>{column}</TableCell>
              ))}
            </TableRow>
          </TableHead>
          <TableBody>
            <TableRow selected={sourceDeviceIdFilter === ""}>
              <TableCell>
                <Button
                  onClick={() => setSourceDeviceIdFilter("")}
                  size="small"
                  variant={sourceDeviceIdFilter === "" ? "contained" : "outlined"}
                >
                  All
                </Button>
              </TableCell>
              <TableCell colSpan={5}>All device records included by the selected scope</TableCell>
            </TableRow>
            {scopedDevices.map((device) => {
              const selected = sourceDeviceIdFilter === String(device.id);
              return (
                <TableRow hover key={device.id} selected={selected}>
                  <TableCell>
                    <Button
                      onClick={() => setSourceDeviceIdFilter(String(device.id))}
                      size="small"
                      variant={selected ? "contained" : "outlined"}
                    >
                      {selected ? "Selected" : "Use"}
                    </Button>
                  </TableCell>
                  <TableCell>{device.label || device.id}</TableCell>
                  <TableCell>{device.app_version || "-"}</TableCell>
                  <TableCell>{device.package_name || "-"}</TableCell>
                  <TableCell>{device.status || "-"}</TableCell>
                  <TableCell>{formatDateTime(device.last_seen_at)}</TableCell>
                </TableRow>
              );
            })}
          </TableBody>
        </Table>
      </Box>
    </Stack>
  );
};
