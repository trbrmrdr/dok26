import { Pool, PoolClient, types } from "pg";
import config from "../config";
import SchemaUtils from "./schemaUtils";

types.setTypeParser(1082, (value) => (value == null ? null : new Date(value)));
types.setTypeParser(1114, (value) => (value == null ? null : new Date(value)));
types.setTypeParser(1184, (value) => (value == null ? null : new Date(value)));
types.setTypeParser(1700, (value) => (value == null ? null : Number(value)));
types.setTypeParser(20, (value) => (value == null ? null : Number(value)));

class DatabaseConnection {
  private pool: Pool;

  private isConnected = false;

  constructor() {
    this.pool = new Pool(config.database);
    this.pool.on("connect", async (client) => {
      await client.query(SchemaUtils.getSetSchemaSQL());
      this.isConnected = true;
    });
    this.pool.on("error", (error) => {
      this.isConnected = false;
      console.error("pg pool error:", error);
    });
  }

  async connect(): Promise<void> {
    const client = await this.pool.connect();
    try {
      await client.query(SchemaUtils.getCreateSchemaSQL());
      await client.query(SchemaUtils.getSetSchemaSQL());
      await client.query("SELECT 1");
      this.isConnected = true;
    } finally {
      client.release();
    }
  }

  async query<T = any>(sql: string, params: unknown[] = []): Promise<T[]> {
    const result = await this.pool.query(sql, params);
    return result.rows as T[];
  }

  async getClient(): Promise<PoolClient> {
    return this.pool.connect();
  }

  async healthCheck(): Promise<boolean> {
    try {
      await this.query("SELECT 1");
      const missing = await this.query<{ relation_name: string }>(
        `SELECT relation_name
         FROM unnest($1::text[]) AS relation_name
         WHERE to_regclass(relation_name) IS NULL`,
        [SchemaUtils.getRequiredRelations()]
      );
      return missing.length === 0;
    } catch (error) {
      this.isConnected = false;
      return false;
    }
  }

  getPoolStats(): { totalCount: number; idleCount: number; waitingCount: number } {
    return {
      totalCount: this.pool.totalCount,
      idleCount: this.pool.idleCount,
      waitingCount: this.pool.waitingCount
    };
  }

  async close(): Promise<void> {
    await this.pool.end();
    this.isConnected = false;
  }

  get connected(): boolean {
    return this.isConnected;
  }
}

export const db = new DatabaseConnection();

export default db;
