import { NextFunction, Request, Response } from "express";

export const requestLogger = (req: Request, res: Response, next: NextFunction): void => {
  if (req.path.startsWith("/api/health")) {
    next();
    return;
  }

  const startedAt = Date.now();
  const finish = () => {
    const duration = Date.now() - startedAt;
    const line = `${req.method} ${req.originalUrl} ${res.statusCode} ${duration}ms`;
    if (res.statusCode >= 400 || duration > 1500) {
      console.warn(line);
    } else {
      console.log(line);
    }
    res.removeListener("finish", finish);
  };

  res.on("finish", finish);
  next();
};

export default requestLogger;
