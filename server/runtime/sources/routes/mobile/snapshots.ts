import { Router } from "express";
import { storeSnapshot } from "../../services/snapshots.service";
import { asObject } from "../../utils/json";

const router = Router();

router.post("/snapshots", async (req, res, next) => {
  try {
    const result = await storeSnapshot(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

export default router;
