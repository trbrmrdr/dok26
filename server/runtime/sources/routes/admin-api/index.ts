import { Router } from "express";
import SchemaUtils from "../../database/schemaUtils";
import chartsRouter from "./charts";
import devicesRouter from "./devices";
import mapRouter from "./map";
import resourcesRouter from "./resources";

const router = Router();

router.get("/", (_req, res) => {
  res.json({
    ok: true,
    schema: SchemaUtils.getSchemaName(),
    endpoints: {
      resources: "/admin-api/resources/:resource",
      devices: "/admin-api/devices",
      runtimeEvents: "/admin-api/devices/:deviceId/runtime-events",
      diagnosticWindow: "/admin-api/devices/:deviceId/diagnostic-window",
      charts: "/admin-api/charts/devices/:deviceId/health",
      map: "/admin-api/map/devices/:deviceId/location-geojson"
    }
  });
});

router.use("/resources", resourcesRouter);
router.use("/devices", devicesRouter);
router.use("/charts", chartsRouter);
router.use("/map", mapRouter);

export default router;
