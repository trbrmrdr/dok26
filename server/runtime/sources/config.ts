import path from "path";
import { PoolConfig } from "pg";

const nodeEnv = process.env.NODE_ENV || "development";
const isDevelopment = nodeEnv === "development";
const isProduction = nodeEnv === "production";

const toBool = (value: string | undefined, fallback = false): boolean => {
  if (value == null || value === "") {
    return fallback;
  }
  return value === "true" || value === "TRUE" || value === "1";
};

const toInt = (value: string | undefined, fallback: number): number => {
  const parsed = Number(value);
  return Number.isFinite(parsed) ? parsed : fallback;
};

const corsOrigins = (process.env.CORS_ORIGINS || "")
  .split(",")
  .map((item) => item.trim())
  .filter(Boolean);

const database: PoolConfig = {
  host: process.env.DB_HOST || "144.31.198.70",
  port: toInt(process.env.DB_PORT, 5432),
  database: process.env.DB_NAME || "n8n_db",
  user: process.env.DB_USER || "n8n",
  password: process.env.DB_PASSWORD || "n8npass",
  ssl: toBool(process.env.DB_SSL, false) ? { rejectUnauthorized: false } : false,
  max: toInt(process.env.DB_MAX, 10),
  idleTimeoutMillis: 60_000,
  connectionTimeoutMillis: toInt(process.env.DB_CONNECTION_TIMEOUT_MS, 3_000),
  keepAlive: true
};

export const config = {
  env: nodeEnv,
  isDevelopment,
  isProduction,
  serverPort: toInt(process.env.SERVER_PORT || process.env.PORT, 4100),
  adminUser: process.env.ADMIN_USER || "admin",
  adminPassword: process.env.ADMIN_PASSWORD || "230490admin",
  ingestKey: process.env.WATCH_GUARD_INGEST_KEY || process.env.INGEST_KEY || "",
  corsOrigins,
  serverVersion: "0.1.0",
  schemaName: "dok26",
  runtimeRoot: path.resolve(__dirname, ".."),
  database
};

export default config;
