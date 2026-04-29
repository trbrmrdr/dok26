import { Router } from "express";
import { acknowledgeSync, getSyncCursors } from "../../services/sync-cursors.service";
import { asObject } from "../../utils/json";

const router = Router();

router.get("/sync/cursors/:deviceId", async (req, res, next) => {
  try {
    const result = await getSyncCursors(req.params.deviceId);
    res.json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

router.post("/sync/ack", async (req, res, next) => {
  try {
    const cursor = await acknowledgeSync(asObject(req.body));
    res.json({ ok: true, cursor });
  } catch (error) {
    next(error);
  }
});

export default router;
