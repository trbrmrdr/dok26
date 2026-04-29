import { NextFunction, Request, Response, Router } from "express";
import config from "../../config";
import { ApiError } from "../../middleware/error-handler";
import devicesRouter from "./devices";
import healthDataRouter from "./health-data";
import locationRouter from "./location";
import runtimeLogsRouter from "./runtime-logs";
import snapshotsRouter from "./snapshots";
import syncRouter from "./sync";

const router = Router();

export const requireMobileAccess = (req: Request, _res: Response, next: NextFunction): void => {
  try {
    if (!config.ingestKey) {
      next();
      return;
    }
    const header = req.header("X-Watch-Guard-Key") || req.header("X-Ingest-Key");
    if (header !== config.ingestKey) {
      throw new ApiError("Invalid ingest key", 401);
    }
    next();
  } catch (error) {
    next(error);
  }
};

router.use(requireMobileAccess);
router.use(devicesRouter);
router.use(locationRouter);
router.use(healthDataRouter);
router.use(runtimeLogsRouter);
router.use(snapshotsRouter);
router.use(syncRouter);

export default router;
