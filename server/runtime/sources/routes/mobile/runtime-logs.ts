import { Router } from "express";
import { storeRuntimeLogChunk } from "../../services/runtime-log-chunks.service";
import { asObject } from "../../utils/json";

const router = Router();

router.post("/runtime/log-chunks", async (req, res, next) => {
  try {
    const result = await storeRuntimeLogChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

export default router;
