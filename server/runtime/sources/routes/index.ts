import { Router } from "express";
import config from "../config";
import { ensureDatabaseConnection } from "../middleware/error-handler";
import healthRouter from "./health";

const router = Router();

router.use("/health", healthRouter);
router.use(ensureDatabaseConnection);

router.get("/hello", (_req, res) => {
  res.json({
    ok: true,
    message: "dok26 api router is alive",
    schema: config.schemaName,
    timestamp: new Date().toISOString()
  });
});

export default router;
