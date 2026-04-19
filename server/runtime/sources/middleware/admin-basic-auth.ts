import { NextFunction, Request, Response } from "express";
import config from "../config";

export const adminBasicAuth = (req: Request, res: Response, next: NextFunction): void => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith("Basic ")) {
    res.set("WWW-Authenticate", 'Basic realm="WatchGuardAdmin"');
    res.status(401).send("Unauthorized");
    return;
  }

  const decoded = Buffer.from(header.replace("Basic ", ""), "base64").toString();
  const [user, password] = decoded.split(":");

  if (user === config.adminUser && password === config.adminPassword) {
    next();
    return;
  }

  res.status(403).send("Forbidden");
};

export default adminBasicAuth;
