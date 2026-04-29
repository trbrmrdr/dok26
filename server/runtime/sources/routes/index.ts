import { Router } from "express";
import config from "../config";
import { ensureDatabaseConnection } from "../middleware/error-handler";
import healthRouter from "./health";
import ingestRouter from "./ingest";
import mobileRouter from "./mobile";

const router = Router();

router.use("/health", healthRouter);
router.use(ensureDatabaseConnection);
router.use("/mobile", mobileRouter);
router.use(ingestRouter);

router.get("/hello", (_req, res) => {
  res.json({
    ok: true,
    message: "dok26 api router is alive",
    schema: config.schemaName,
    timestamp: new Date().toISOString()
  });
});

export default router;
