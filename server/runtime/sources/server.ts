import "dotenv/config";

import cors from "cors";
import express from "express";
import rateLimit from "express-rate-limit";
import { networkInterfaces } from "os";
import config from "./config";
import db from "./database/connection";
import adminBasicAuth from "./middleware/admin-basic-auth";
import { ensureDatabaseConnection, errorHandler } from "./middleware/error-handler";
import requestLogger from "./middleware/logger";
import apiRouter from "./routes/index";
import adminRouter from "./routes/admin";
import adminApiRouter from "./routes/admin-api";

const app = express();

if (config.isProduction) {
  app.set("trust proxy", 1);
}

app.use(
  cors({
    origin: (origin, callback) => {
      if (!origin) {
        callback(null, true);
        return;
      }
      if (config.corsOrigins.length === 0 && !config.isProduction) {
        callback(null, true);
        return;
      }
      if (config.corsOrigins.includes(origin)) {
        callback(null, true);
        return;
      }
      callback(new Error(`Origin ${origin} is not allowed`));
    },
    credentials: true
  })
);

app.use(express.json({ limit: "5mb" }));
app.use(express.urlencoded({ extended: true, limit: "5mb" }));
app.use(requestLogger);

app.use(
  rateLimit({
    windowMs: 60_000,
    max: 240,
    standardHeaders: true,
    legacyHeaders: false
  })
);

app.use("/api", apiRouter);
app.use("/admin-api", adminBasicAuth, ensureDatabaseConnection, adminApiRouter);
app.use("/admin", adminBasicAuth, ensureDatabaseConnection, adminRouter);

app.get("/", (_req, res) => {
  res.json({
    ok: true,
    service: "watch_guard_server",
    version: config.serverVersion,
    timestamp: new Date().toISOString()
  });
});

const shutdown = async (signal: string): Promise<void> => {
  console.log(`Received ${signal}. Shutting down...`);
  try {
    await db.close();
  } catch (error) {
    console.error("Failed to close database pool cleanly:", error);
  } finally {
    process.exit(0);
  }
};

app.use((req, res) => {
  res.status(404).json({
    success: false,
    message: `Route not found: ${req.method} ${req.originalUrl}`
  });
});

app.use(errorHandler);

const serverUrl = (host: string, port: number): string => `http://${host}:${port}/`;

const lanServerUrls = (port: number): string[] => {
  const urls = new Set<string>();

  for (const entries of Object.values(networkInterfaces())) {
    for (const entry of entries ?? []) {
      if (String(entry.family) !== "IPv4" || entry.internal) {
        continue;
      }
      urls.add(serverUrl(entry.address, port));
    }
  }

  return Array.from(urls).sort();
};

const logStartupUrls = (port: number): void => {
  const localUrl = serverUrl("localhost", port);
  const lanUrls = lanServerUrls(port);

  console.log(`Local server URL: ${localUrl}`);
  if (lanUrls.length === 0) {
    console.log("Phone debug URL: no LAN IPv4 address found");
    console.log("Use the computer LAN IP instead of localhost in app_environment.dart");
    return;
  }

  console.log(`Phone debug URL: ${lanUrls[0]}`);
  if (lanUrls.length > 1) {
    console.log(`All LAN server URLs: ${lanUrls.join(", ")}`);
  }
  console.log("Use the phone debug URL instead of localhost in app_environment.dart");
};

const start = async (): Promise<void> => {
  app.listen(config.serverPort, () => {
    console.log(`Watch Guard server listening on :${config.serverPort}`);
    logStartupUrls(config.serverPort);
    console.log(
      `Database target: host=${config.database.host} port=${config.database.port} db=${config.database.database} schema=${config.schemaName}`
    );
  });

  try {
    await db.connect();
    console.log(`Database connected. Schema=${config.schemaName}`);
  } catch (error) {
    console.error("Database bootstrap failed. Server is up, but health/admin will stay unavailable until DB is reachable.", error);
  }
};

process.on("SIGINT", () => void shutdown("SIGINT"));
process.on("SIGTERM", () => void shutdown("SIGTERM"));

void start();
