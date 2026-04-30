import { Router } from "express";
import { asObject } from "../../utils/json";
import {
  getDeviceBootstrap,
  getDeviceRuntimePolicy,
  registerDevice,
  updateDeviceState
} from "../../services/devices.service";

const router = Router();

router.post("/devices/register", async (req, res, next) => {
  try {
    const result = await registerDevice(asObject(req.body));
    res.status(201).json({
      ok: true,
      ...result,
      endpoints: {
        bootstrap: `/api/mobile/devices/${result.device.id}/bootstrap`,
        policy: `/api/mobile/devices/${result.device.id}/policy`,
        updateState: `/api/mobile/devices/${result.device.id}/state`,
        locationChunks: "/api/mobile/location/chunks",
        healthChunks: "/api/mobile/health/chunks",
        runtimeLogChunks: "/api/mobile/runtime/log-chunks",
        snapshots: "/api/mobile/snapshots",
        syncCursors: `/api/mobile/sync/cursors/${result.device.id}`,
        syncAck: "/api/mobile/sync/ack"
      }
    });
  } catch (error) {
    next(error);
  }
});

router.get("/devices/:deviceId/bootstrap", async (req, res, next) => {
  try {
    const result = await getDeviceBootstrap(req.params.deviceId);
    res.json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.get("/devices/:deviceId/policy", async (req, res, next) => {
  try {
    const policy = await getDeviceRuntimePolicy(req.params.deviceId);
    res.json({ ok: true, policy });
  } catch (error) {
    next(error);
  }
});

router.patch("/devices/:deviceId/state", async (req, res, next) => {
  try {
    const device = await updateDeviceState(req.params.deviceId, asObject(req.body));
    res.json({ ok: true, device });
  } catch (error) {
    next(error);
  }
});

export default router;
