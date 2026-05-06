import '../sync/connector_adapter.dart';
import 'discovered_device.dart';
import 'forms.dart';

class WatchDeviceRules {
  const WatchDeviceRules._();

  static String layerLabelForAdapter(ConnectorAdapter adapter) {
    return switch (adapter.layer) {
      ConnectorLayer.healthLayer => 'L1 · Health layer',
      ConnectorLayer.xiaomiWearableSdk => 'L2 · Xiaomi Wearable SDK',
      ConnectorLayer.zeppAppSdk => 'L0 · Zepp App SDK',
      ConnectorLayer.haylouFitCloudSdk => 'L2 · Haylou FitCloud SDK',
      ConnectorLayer.vendorSdk => 'L2 · Vendor SDK',
      ConnectorLayer.internalCompanion => 'L3 · Internal companion',
    };
  }

  static String syncButtonLabelForAdapter(String adapterId) {
    return switch (adapterId) {
      'xiaomi_wearable_sdk' => 'Xiaomi SDK sync',
      'haylou_fitcloud_sdk' => 'Haylou SDK sync',
      'zepp_app_sdk' => 'Zepp SDK sync',
      'health_layer' => 'Health sync',
      'vendor_sdk' => 'BLE sync',
      _ => 'Sync layer',
    };
  }

  static String fallbackFreshnessTarget(String adapterId) {
    return switch (adapterId) {
      'xiaomi_wearable_sdk' =>
        'Нормальная свежесть: Xiaomi Wearable SDK должен отдавать latest health и history sync напрямую через поддерживаемый Xiaomi watch/app bridge. Пока SDK-доступ не подтверждён, рабочий fallback — Mi Fitness -> Health Connect.',
      'zepp_app_sdk' =>
        'Нормальная свежесть: Watch Guard всегда проверяет Health Connect как L1-маршрут, а Zepp SDK/API используется только если реальный native bridge отдаёт данные. Steps-only не закрывает health-задачу без HR.',
      'health_layer' =>
        'Нормальная свежесть: системный health-слой обновляет summary пакетно. Если данные старые, открой companion app и затем запроси sync.',
      'haylou_fitcloud_sdk' =>
        'Нормальная свежесть: Haylou/FitCloud SDK подтягивает latest health и history sync после foreground-сессии. Если данных нет, открой Haylou Fun и повтори sync рядом с часами.',
      'vendor_sdk' =>
        'Нормальная свежесть: vendor/BLE слой должен подтягивать новые данные после foreground-сессии и ручного refresh.',
      _ =>
        'Research-слой не считается основным. Для боевого режима ориентируйся на Health Layer или Vendor SDK.',
    };
  }

  static bool shouldUseHaylouFitCloudSdk(DeviceBinding binding) {
    return binding.adapterId == 'haylou_fitcloud_sdk' ||
        (binding.adapterId == 'vendor_sdk' &&
            isHaylouFitCloudIdentity(
              watchModel: binding.watchModel,
              bluetoothName: binding.bluetoothName,
              companionApp: binding.companionApp,
            ));
  }

  static bool shouldAutoAddScannedDevice(
    DiscoveredDevice device, {
    required bool knownWatchModel,
  }) {
    if (knownWatchModel) {
      return true;
    }
    final identity = '${device.name} ${device.address}'.toLowerCase();
    return identity.contains('haylou') ||
        identity.contains('fitcloud') ||
        identity.contains('liesheng') ||
        identity.contains('gloryfit') ||
        identity.contains('amazfit') ||
        identity.contains('zepp') ||
        identity.contains('redmi watch') ||
        identity.contains('mi watch') ||
        identity.contains('ls05');
  }

  static bool isHaylouFitCloudIdentity({
    required String watchModel,
    required String bluetoothName,
    required String companionApp,
  }) {
    final identity = '$watchModel $bluetoothName $companionApp'.toLowerCase();
    return identity.contains('haylou') ||
        identity.contains('fitcloud') ||
        identity.contains('yingsheng') ||
        identity.contains('liesheng') ||
        identity.contains('gloryfit') ||
        identity.contains('ls05');
  }

  static bool isHaylouFitCloudHealthSource({
    String? sourcePackageName,
    String? sourceLabel,
    Iterable<String?> sampleSourcePackageNames = const <String?>[],
    Iterable<String?> sampleSourceLabels = const <String?>[],
  }) {
    final identity = <String>[
      sourcePackageName ?? '',
      sourceLabel ?? '',
      ...sampleSourcePackageNames.map((item) => item ?? ''),
      ...sampleSourceLabels.map((item) => item ?? ''),
    ].join(' ').toLowerCase();
    return identity.contains('com.yingsheng.hayloufun') ||
        identity.contains('haylou') ||
        identity.contains('fitcloud') ||
        identity.contains('yingsheng');
  }

  static bool isZeppHealthSource({
    String? sourcePackageName,
    String? sourceLabel,
    Iterable<String?> sampleSourcePackageNames = const <String?>[],
    Iterable<String?> sampleSourceLabels = const <String?>[],
  }) {
    final identity = <String>[
      sourcePackageName ?? '',
      sourceLabel ?? '',
      ...sampleSourcePackageNames.map((item) => item ?? ''),
      ...sampleSourceLabels.map((item) => item ?? ''),
    ].join(' ').toLowerCase();
    return identity.contains('com.huami.watch.hmwatchmanager') ||
        identity.contains('com.zepp') ||
        identity.contains('zepp') ||
        identity.contains('amazfit') ||
        identity.contains('huami');
  }

  static bool isXiaomiCompanionIdentity({
    required String watchModel,
    required String bluetoothName,
    required String companionApp,
  }) {
    final identity = '$watchModel $bluetoothName $companionApp'.toLowerCase();
    return identity.contains('redmi') ||
        identity.contains('xiaomi') ||
        identity.contains('mi watch') ||
        identity.contains('mi fit') ||
        identity.contains('mi fitness');
  }
}
