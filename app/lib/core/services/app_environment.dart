import 'package:flutter/foundation.dart';

class AppEnvironment {
  AppEnvironment._();

  static const String productionServerBaseUrl = 'https://api.dok26.z4m.online';
  static const String productionSiteBaseUrl = 'https://dok26.z4m.online';
  static const String androidLocalServerBaseUrl = 'http://10.0.2.2:4100';
  static const String localServerBaseUrl = 'http://localhost:4100';
  static const String serverBaseUrlOverride = String.fromEnvironment(
    'WATCH_GUARD_SERVER_URL',
  );
  static const String serverIngestKeyOverride = String.fromEnvironment(
    'WATCH_GUARD_INGEST_KEY',
  );
  static const String apkMetadataUrlOverride = String.fromEnvironment(
    'APK_METADATA_URL',
  );

  static String get defaultServerBaseUrl {
    if (serverBaseUrlOverride.trim().isNotEmpty) {
      return serverBaseUrlOverride.trim();
    }
    if (kReleaseMode) {
      return productionServerBaseUrl;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return androidLocalServerBaseUrl;
    }
    return localServerBaseUrl;
  }

  static String effectiveServerBaseUrl(String configuredValue) {
    final trimmed = configuredValue.trim();
    if (trimmed.isEmpty) {
      return defaultServerBaseUrl;
    }
    if (_isHostedDok26Web && _isLocalServerUrl(trimmed)) {
      return productionServerBaseUrl;
    }
    return trimmed;
  }

  static String effectiveServerIngestKey(String configuredValue) {
    final trimmed = configuredValue.trim();
    return trimmed.isEmpty ? serverIngestKeyOverride.trim() : trimmed;
  }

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

  static bool get _isHostedDok26Web {
    if (!kIsWeb) {
      return false;
    }
    final host = Uri.base.host;
    return host == 'dok26.z4m.online' || host.endsWith('.dok26.z4m.online');
  }

  static bool _isLocalServerUrl(String value) {
    final parsed = Uri.tryParse(value);
    final host = parsed?.host.trim().toLowerCase() ?? '';
    return host == 'localhost' || host == '127.0.0.1' || host == '10.0.2.2';
  }
}
