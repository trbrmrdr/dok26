import { Router } from "express";
import {
  getDeviceDiagnostics,
  listDiagnosticsDevices,
  listMapDevices,
  listMapLocationChunks,
  registerDevice
} from "../services/devices.service";
import { storeHealthChunk } from "../services/health-chunks.service";
import { storeLocationChunk } from "../services/location-chunks.service";
import { storeRuntimeLogChunk } from "../services/runtime-log-chunks.service";
import { storeSnapshot } from "../services/snapshots.service";
import { asObject } from "../utils/json";
import { requireMobileAccess } from "./mobile";

const router = Router();

router.use(requireMobileAccess);

router.post("/devices/register", async (req, res, next) => {
  try {
    const result = await registerDevice(asObject(req.body));
    res.status(201).json({
      ok: true,
      ...result,
      endpoints: {
        locationChunk: "/api/ingest/location-chunk",
        healthChunk: "/api/ingest/health-chunk",
        runtimeLogChunk: "/api/ingest/runtime-log-chunk",
        deviceSnapshot: "/api/ingest/device-snapshot",
        mobile: {
          locationChunks: "/api/mobile/location/chunks",
          healthChunks: "/api/mobile/health/chunks",
          runtimeLogChunks: "/api/mobile/runtime/log-chunks",
          snapshots: "/api/mobile/snapshots",
          syncAck: "/api/mobile/sync/ack"
        }
      }
    });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/location-chunk", async (req, res, next) => {
  try {
    const result = await storeLocationChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/health-chunk", async (req, res, next) => {
  try {
    const result = await storeHealthChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/runtime-log-chunk", async (req, res, next) => {
  try {
    const result = await storeRuntimeLogChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.post("/ingest/device-snapshot", async (req, res, next) => {
  try {
    const result = await storeSnapshot(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.get("/map/devices", async (req, res, next) => {
  try {
    const rows = await listMapDevices(req.query.limit);
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/map/devices/:deviceId/location-chunks", async (req, res, next) => {
  try {
    const rows = await listMapLocationChunks(req.params.deviceId, req.query.limit);
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/diagnostics/devices", async (req, res, next) => {
  try {
    const rows = await listDiagnosticsDevices(req.query.limit);
    res.json({ ok: true, data: rows });
  } catch (error) {
    next(error);
  }
});

router.get("/diagnostics/devices/:deviceId", async (req, res, next) => {
  try {
    const result = await getDeviceDiagnostics(req.params.deviceId);
    res.json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

export default router;
