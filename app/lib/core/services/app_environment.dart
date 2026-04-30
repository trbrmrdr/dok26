class AppEnvironment {
  AppEnvironment._();

  static const String productionServerBaseUrl = 'https://api.dok26.z4m.online';
  static const String productionSiteBaseUrl = 'https://dok26.z4m.online';
  static const String serverBaseUrlOverride = String.fromEnvironment(
    'WATCH_GUARD_SERVER_URL',
  );
  static const String apkMetadataUrlOverride = String.fromEnvironment(
    'APK_METADATA_URL',
  );

  static String get defaultServerBaseUrl {
    if (serverBaseUrlOverride.trim().isNotEmpty) {
      return serverBaseUrlOverride.trim();
    }
    return productionServerBaseUrl;
  }

  static String effectiveServerBaseUrl(String _) => defaultServerBaseUrl;

  static String effectiveApkMetadataUrl(String configuredValue) {
    final trimmed = configuredValue.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
    if (apkMetadataUrlOverride.trim().isNotEmpty) {
      return apkMetadataUrlOverride.trim();
    }
    return '$productionSiteBaseUrl/downloads/android-apk.json';
  }

  static String resolveSiteUrl(String rawPathOrUrl) {
    final trimmed = rawPathOrUrl.trim();
    if (trimmed.isEmpty) {
      return productionSiteBaseUrl;
    }
    final parsed = Uri.tryParse(trimmed);
    if (parsed != null && parsed.hasScheme) {
      return trimmed;
    }
    final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return Uri.parse(productionSiteBaseUrl).resolve(path).toString();
  }
}
