import "dotenv/config";

import cors from "cors";
import express from "express";
import rateLimit from "express-rate-limit";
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

const start = async (): Promise<void> => {
  app.listen(config.serverPort, () => {
    console.log(`Watch Guard server listening on :${config.serverPort}`);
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
