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

const requiredInProduction = (name: string, fallback: string): string => {
  const value = process.env[name];
  if (isProduction && (!value || value.trim() === "")) {
    throw new Error(`${name} is required in production`);
  }
  return value || fallback;
};

const corsOrigins = (process.env.CORS_ORIGINS || "")
  .split(",")
  .map((item) => item.trim())
  .filter(Boolean);

const database: PoolConfig = {
  host: requiredInProduction("DB_HOST", "144.31.198.70"),
  port: toInt(process.env.DB_PORT, 5432),
  database: requiredInProduction("DB_NAME", "n8n_db"),
  user: requiredInProduction("DB_USER", "n8n"),
  password: requiredInProduction("DB_PASSWORD", "n8npass"),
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
  adminUser: requiredInProduction("ADMIN_USER", "admin"),
  adminPassword: requiredInProduction("ADMIN_PASSWORD", "230490admin"),
  corsOrigins,
  serverVersion: "0.1.0",
  schemaName: "dok26",
  runtimeRoot: path.resolve(__dirname, ".."),
  database
};

export default config;
