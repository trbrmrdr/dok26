import { Router } from "express";
import { storeLocationChunk } from "../../services/location-chunks.service";
import { asObject } from "../../utils/json";

const router = Router();

router.post("/location/chunks", async (req, res, next) => {
  try {
    const result = await storeLocationChunk(asObject(req.body));
    res.status(201).json({ ok: true, ...result });
  } catch (error) {
    next(error);
  }
});

export default router;
