import crypto from "crypto";
import { NextFunction, Request, Response } from "express";
import config from "../config";

const secureCompare = (left: string, right: string): boolean => {
  const leftBuffer = Buffer.from(left);
  const rightBuffer = Buffer.from(right);
  return (
    leftBuffer.length === rightBuffer.length &&
    crypto.timingSafeEqual(leftBuffer, rightBuffer)
  );
};

export const adminBasicAuth = (req: Request, res: Response, next: NextFunction): void => {
  const header = req.headers.authorization;
  if (!header || !header.startsWith("Basic ")) {
    res.set("WWW-Authenticate", 'Basic realm="WatchGuardAdmin"');
    res.status(401).send("Unauthorized");
    return;
  }

  const decoded = Buffer.from(header.replace("Basic ", ""), "base64").toString();
  const separator = decoded.indexOf(":");
  const user = separator >= 0 ? decoded.slice(0, separator) : "";
  const password = separator >= 0 ? decoded.slice(separator + 1) : "";

  if (
    secureCompare(user, config.adminUser) &&
    secureCompare(password, config.adminPassword)
  ) {
    next();
    return;
  }

  res.status(403).send("Forbidden");
};

export default adminBasicAuth;
