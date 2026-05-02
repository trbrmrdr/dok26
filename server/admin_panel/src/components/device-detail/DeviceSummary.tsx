import { Box, Typography } from "@mui/material";
import type { AdminRecord } from "./types";
import { formatDateTime, formatValue } from "./utils";

export const DeviceSummary = ({
  device,
  diagnostics,
  mapLatest
}: {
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
    ["Package", device.package_name],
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
