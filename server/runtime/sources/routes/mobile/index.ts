import { NextFunction, Request, Response, Router } from "express";
import devicesRouter from "./devices";
import healthDataRouter from "./health-data";
import locationRouter from "./location";
import runtimeLogsRouter from "./runtime-logs";
import snapshotsRouter from "./snapshots";
import syncRouter from "./sync";

const router = Router();

export const requireMobileAccess = (
  _req: Request,
  _res: Response,
  next: NextFunction
): void => {
  next();
};

router.use(devicesRouter);
router.use(locationRouter);
router.use(healthDataRouter);
router.use(runtimeLogsRouter);
router.use(snapshotsRouter);
router.use(syncRouter);

export default router;
