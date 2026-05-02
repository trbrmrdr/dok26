class AppEnvironment {
  AppEnvironment._();

  static const String productionSiteBaseUrl = 'https://dok26.z4m.online';
  static const String apkMetadataUrlOverride = String.fromEnvironment(
    'APK_METADATA_URL',
  );

  static String effectiveServerBaseUrl(String _) => 'https://api.dok26.z4m.online';
  // static String effectiveServerBaseUrl(String _) => 'http://172.16.254.170:4100/';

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
