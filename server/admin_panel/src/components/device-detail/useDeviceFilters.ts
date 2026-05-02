import { useEffect, useMemo, useState } from "react";
import type { AdminRecord, DeviceFilters, DeviceScopeMode } from "./types";
import { buildDeviceDataQuery, uniqueDeviceValues } from "./utils";

export const useDeviceFilters = (
  scopedDevices: AdminRecord[],
  deviceScope: DeviceScopeMode,
  filterOptions?: { appVersions?: string[]; packageNames?: string[] }
) => {
  const [sourceDeviceIdFilter, setSourceDeviceIdFilter] = useState("");
  const [appVersionFilter, setAppVersionFilter] = useState("");
  const [packageNameFilter, setPackageNameFilter] = useState("");
  const [statusFilter, setStatusFilter] = useState("");

  const filters = useMemo<DeviceFilters>(
    () => ({
      appVersion: appVersionFilter,
      packageName: packageNameFilter,
      sourceDeviceId: sourceDeviceIdFilter,
      status: statusFilter
    }),
    [appVersionFilter, packageNameFilter, sourceDeviceIdFilter, statusFilter]
  );
  const deviceDataQuery = useMemo(
    () => buildDeviceDataQuery(deviceScope, filters),
    [deviceScope, filters]
  );
  const appVersionOptions = useMemo(
    () => [
      ...new Set([
        ...(filterOptions?.appVersions || []),
        ...uniqueDeviceValues(scopedDevices, "app_version")
      ])
    ].sort((left, right) => left.localeCompare(right)),
    [filterOptions?.appVersions, scopedDevices]
  );
  const packageNameOptions = useMemo(
    () => [
      ...new Set([
        ...(filterOptions?.packageNames || []),
        ...uniqueDeviceValues(scopedDevices, "package_name")
      ])
    ].sort((left, right) => left.localeCompare(right)),
    [filterOptions?.packageNames, scopedDevices]
  );
  const statusOptions = useMemo(
    () => uniqueDeviceValues(scopedDevices, "status"),
    [scopedDevices]
  );

  useEffect(() => {
    const ids = new Set(scopedDevices.map((device) => String(device.id || "")));
    if (sourceDeviceIdFilter && !ids.has(sourceDeviceIdFilter)) {
      setSourceDeviceIdFilter("");
    }
  }, [scopedDevices, sourceDeviceIdFilter]);

  useEffect(() => {
    if (appVersionFilter && appVersionOptions.length && !appVersionOptions.includes(appVersionFilter)) {
      setAppVersionFilter("");
    }
    if (packageNameFilter && packageNameOptions.length && !packageNameOptions.includes(packageNameFilter)) {
      setPackageNameFilter("");
    }
    if (statusFilter && statusOptions.length && !statusOptions.includes(statusFilter)) {
      setStatusFilter("");
    }
  }, [
    appVersionFilter,
    appVersionOptions,
    packageNameFilter,
    packageNameOptions,
    statusFilter,
    statusOptions
  ]);

  return {
    appVersionFilter,
    appVersionOptions,
    deviceDataQuery,
    packageNameFilter,
    packageNameOptions,
    setAppVersionFilter,
    setPackageNameFilter,
    setSourceDeviceIdFilter,
    setStatusFilter,
    sourceDeviceIdFilter,
    statusFilter,
    statusOptions
  };
};
