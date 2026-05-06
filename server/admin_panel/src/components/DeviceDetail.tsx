import { Box, Button, Stack, Typography } from "@mui/material";
import { useState } from "react";
import { Loading, Title, useRedirect } from "react-admin";
import { useParams } from "react-router-dom";
import { adminApiUrl } from "../utils/adminApi";
import { DeviceDiagnosticsTool } from "./DeviceDiagnosticsTool";
import { PhoneConfigPanel } from "./device-config/PhoneConfigPanel";
import { DataScopeSection } from "./device-detail/DataScopeSection";
import { DeviceSummary } from "./device-detail/DeviceSummary";
import { Section } from "./device-detail/Section";
import { useAdminFetch } from "./device-detail/useAdminFetch";
import { useDeviceFilters } from "./device-detail/useDeviceFilters";
import type { DeviceDetailResponse, DeviceScopeMode } from "./device-detail/types";

export const DeviceShow = () => {
  const { id } = useParams();
  const redirect = useRedirect();
  const deviceId = id ? decodeURIComponent(id) : "";
  const [deviceScope, setDeviceScope] = useState<DeviceScopeMode>("linked");
  const detailUrl = deviceId
    ? `${adminApiUrl}/devices/${encodeURIComponent(deviceId)}?scope=${deviceScope}`
    : null;
  const detail = useAdminFetch<DeviceDetailResponse>(detailUrl);
  const scopedDevices = detail.data?.scope?.devices || [];
  const filters = useDeviceFilters(
    scopedDevices,
    deviceScope,
    detail.data?.filterOptions
  );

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

      <Section title="Data scope">
        <DataScopeSection
          appVersionFilter={filters.appVersionFilter}
          appVersionOptions={filters.appVersionOptions}
          deviceScope={deviceScope}
          packageNameFilter={filters.packageNameFilter}
          packageNameOptions={filters.packageNameOptions}
          scopedDevices={scopedDevices}
          setAppVersionFilter={filters.setAppVersionFilter}
          setDeviceScope={setDeviceScope}
          setPackageNameFilter={filters.setPackageNameFilter}
          setSourceDeviceIdFilter={filters.setSourceDeviceIdFilter}
          setStatusFilter={filters.setStatusFilter}
          sourceDeviceIdFilter={filters.sourceDeviceIdFilter}
          statusFilter={filters.statusFilter}
          statusOptions={filters.statusOptions}
        />
      </Section>

      <Section title="Device">
        <DeviceSummary
          device={detail.data.device}
          diagnostics={detail.data.diagnostics}
          mapLatest={detail.data.mapLatest}
        />
      </Section>

      <Section title="Phone configuration">
        <PhoneConfigPanel
          deviceId={deviceId}
          latestSnapshot={detail.data.recent?.snapshots?.[0] || null}
        />
      </Section>

      <Section title="Diagnostic window">
        <DeviceDiagnosticsTool
          deviceDataQuery={filters.deviceDataQuery}
          deviceId={deviceId}
          deviceScope={deviceScope}
        />
      </Section>
    </Box>
  );
};
