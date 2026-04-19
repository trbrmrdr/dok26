import { Router } from "express";
import config from "../config";
import { checkDatabaseHealth } from "../middleware/error-handler";

const router = Router();

router.get("/", async (_req, res) => {
  const health = await checkDatabaseHealth();
  res.status(health.status === "healthy" ? 200 : 503).json({
    status: health.status === "healthy" ? "OK" : "ERROR",
    timestamp: new Date().toISOString(),
    environment: config.env,
    version: config.serverVersion,
    database: health.details
  });
});

router.get("/ready", async (_req, res) => {
  const health = await checkDatabaseHealth();
  res.status(health.status === "healthy" ? 200 : 503).json({
    ready: health.status === "healthy",
    timestamp: new Date().toISOString(),
    database: health.details
  });
});

router.get("/alive", (_req, res) => {
  res.json({
    alive: true,
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    pid: process.pid
  });
});

router.get("/diagnostics", async (_req, res) => {
  const health = await checkDatabaseHealth();
  res.json({
    timestamp: new Date().toISOString(),
    environment: config.env,
    version: config.serverVersion,
    uptime: process.uptime(),
    memory: process.memoryUsage(),
    database: health.details
  });
});

export default router;
