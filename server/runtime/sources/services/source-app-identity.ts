import { cleanText, JsonObject } from "../utils/json";

export interface SourceAppIdentity {
  sourceAppVersion: string | null;
  sourcePackageName: string | null;
}

export const sourceAppIdentityFromPayload = (body: JsonObject): SourceAppIdentity => ({
  sourceAppVersion: cleanText(body.sourceAppVersion ?? body.source_app_version ?? body.appVersion ?? body.app_version),
  sourcePackageName: cleanText(body.sourcePackageName ?? body.source_package_name ?? body.packageName ?? body.package_name)
});
