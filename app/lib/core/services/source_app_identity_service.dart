import '../models/platform_bridge_models.dart';
import 'platform_bridge_service.dart';

class SourceAppIdentity {
  const SourceAppIdentity({
    required this.appVersion,
    required this.packageName,
  });

  static const SourceAppIdentity empty = SourceAppIdentity(
    appVersion: '',
    packageName: '',
  );

  final String appVersion;
  final String packageName;

  bool matches(SourceAppIdentity other) {
    return appVersion == other.appVersion && packageName == other.packageName;
  }

  SourceAppIdentity fallback(SourceAppIdentity fallback) {
    return SourceAppIdentity(
      appVersion: appVersion.isEmpty ? fallback.appVersion : appVersion,
      packageName: packageName.isEmpty ? fallback.packageName : packageName,
    );
  }

  factory SourceAppIdentity.fromRuntime(PlatformRuntimeSnapshot runtime) {
    return SourceAppIdentity(
      appVersion: _clean(runtime.appVersion),
      packageName: _clean(runtime.packageName),
    );
  }

  static String _clean(String value) => value.trim();
}

class SourceAppIdentityService {
  SourceAppIdentityService._();

  static Future<SourceAppIdentity>? _cached;

  static Future<SourceAppIdentity> current() {
    final cached = _cached;
    if (cached != null) {
      return cached;
    }
    final created = _load();
    _cached = created;
    return created;
  }

  static void resetForTests() {
    _cached = null;
  }

  static Future<SourceAppIdentity> _load() async {
    try {
      final runtime = await const PlatformBridgeService().inspectRuntime();
      return SourceAppIdentity.fromRuntime(runtime);
    } catch (_) {
      return SourceAppIdentity.empty;
    }
  }
}
