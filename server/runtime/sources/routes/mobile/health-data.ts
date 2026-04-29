import { Router } from "express";
import { storeHealthChunk } from "../../services/health-chunks.service";
import { asObject } from "../../utils/json";

const router = Router();

router.post("/health/chunks", async (req, res, next) => {
  try {
    const result = await storeHealthChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

export default router;
