import { NextFunction, Request, Response } from "express";
import db from "../database/connection";

type DbLike = {
  query: <T = any>(sql: string, params?: unknown[]) => Promise<T[]>;
};

export class ApiError extends Error {
  constructor(
    message: string,
    public readonly status: number = 500
  ) {
    super(message);
  }
}

const isPgError = (error: any): boolean => {
  return Boolean(error?.code) || String(error?.message || "").toLowerCase().includes("database");
};

const isConnectionFailure = (error: any): boolean => {
  const message = String(error?.message || "").toLowerCase();
  return (
    error?.code === "ECONNREFUSED" ||
    error?.code === "ETIMEDOUT" ||
    message.includes("connection timeout") ||
    message.includes("connection terminated") ||
    message.includes("connect econnrefused")
  );
};

export const safeDbQuery = async <T>(
  queryFn: () => Promise<T>,
  context?: string
): Promise<T> => {
  try {
    return await queryFn();
  } catch (error: any) {
    console.error(`DB query error${context ? ` [${context}]` : ""}:`, error);
    throw error;
  }
};

export const safeDbTransaction = async <T>(
  txFn: (client: DbLike) => Promise<T>,
  context?: string
): Promise<T> => {
  const client = await db.getClient();
  const tx: DbLike = {
    query: async <R = any>(sql: string, params: unknown[] = []) => {
      const result = await client.query(sql, params);
      return result.rows as R[];
    }
  };

  await client.query("BEGIN");
  try {
    const result = await txFn(tx);
    await client.query("COMMIT");
    return result;
  } catch (error: any) {
    await client.query("ROLLBACK");
    console.error(`DB transaction error${context ? ` [${context}]` : ""}:`, error);
    throw error;
  } finally {
    client.release();
  }
};

export const checkDatabaseHealth = async (): Promise<{
  status: "healthy" | "unhealthy";
  details: {
    connected: boolean;
    responseTime: number;
    poolStats: ReturnType<typeof db.getPoolStats>;
    lastError?: string;
  };
}> => {
  const startedAt = Date.now();
  try {
    const connected = await db.healthCheck();
    return {
      status: connected ? "healthy" : "unhealthy",
      details: {
        connected: db.connected,
        responseTime: Date.now() - startedAt,
        poolStats: db.getPoolStats()
      }
    };
  } catch (error: any) {
    return {
      status: "unhealthy",
      details: {
        connected: false,
        responseTime: Date.now() - startedAt,
        poolStats: db.getPoolStats(),
        lastError: error?.message || "Unknown error"
      }
    };
  }
};

export const ensureDatabaseConnection = async (
  _req: Request,
  res: Response,
  next: NextFunction
): Promise<void> => {
  const health = await checkDatabaseHealth();
  if (health.status === "unhealthy") {
    res.status(503).json({
      success: false,
      message: "Database is unavailable",
      health
    });
    return;
  }
  next();
};

export const errorHandler = (
  error: any,
  _req: Request,
  res: Response,
  _next: NextFunction
): void => {
  if (error instanceof ApiError) {
    res.status(error.status).json({
      success: false,
      message: error.message
    });
    return;
  }

  if (isPgError(error)) {
    res.status(isConnectionFailure(error) ? 503 : 500).json({
      success: false,
      message: isConnectionFailure(error) ? "Database is unavailable" : "Database error",
      detail: error?.message || "Unknown database error"
    });
    return;
  }

  console.error("Unhandled server error:", error);
  res.status(500).json({
    success: false,
    message: error?.message || "Internal server error"
  });
};

export default errorHandler;
