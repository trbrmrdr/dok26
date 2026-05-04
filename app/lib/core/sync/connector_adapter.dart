enum ConnectorLayer {
  healthLayer,
  xiaomiWearableSdk,
  zeppAppSdk,
  haylouFitCloudSdk,
  vendorSdk,
  internalCompanion,
}

class ConnectorRegistry {
  static const List<ConnectorAdapter> items = <ConnectorAdapter>[
    HealthLayerAdapter(),
    XiaomiWearableSdkAdapter(),
    ZeppAppSdkAdapter(),
    HaylouFitCloudSdkAdapter(),
    VendorSdkAdapter(),
    InternalCompanionAdapter(),
  ];

  static ConnectorAdapter byId(String adapterId) {
    return items.firstWhere(
      (item) => item.id == adapterId,
      orElse: () => items.first,
    );
  }
}

abstract class ConnectorAdapter {
  const ConnectorAdapter();

  String get id;
  String get label;
  String get description;
  ConnectorLayer get layer;
  bool get productionReady;
  bool get debugOnly;
}

class HealthLayerAdapter extends ConnectorAdapter {
  const HealthLayerAdapter();

  @override
  String get id => 'health_layer';

  @override
  String get label => 'Health Layer';

  @override
  String get description =>
      'Системный production-слой: Android Health Connect / system health store, HealthKit на iOS. Телефонный датчик оставляем только как debug-path.';

  @override
  ConnectorLayer get layer => ConnectorLayer.healthLayer;

  @override
  bool get productionReady => false;

  @override
  bool get debugOnly => false;
}

class ZeppAppSdkAdapter extends ConnectorAdapter {
  const ZeppAppSdkAdapter();

  @override
  String get id => 'zepp_app_sdk';

  @override
  String get label => 'Zepp App SDK';

  @override
  String get description =>
      'Прямой канал через Zepp app / phone SDK: часы синхронизируются в Zepp, SDK отдаёт health data нашему приложению или серверу без Health Connect.';

  @override
  ConnectorLayer get layer => ConnectorLayer.zeppAppSdk;

  @override
  bool get productionReady => false;

  @override
  bool get debugOnly => false;
}

class XiaomiWearableSdkAdapter extends ConnectorAdapter {
  const XiaomiWearableSdkAdapter();

  @override
  String get id => 'xiaomi_wearable_sdk';

  @override
  String get label => 'Xiaomi Wearable SDK';

  @override
  String get description =>
      'Будущий официальный Xiaomi watch/app SDK канал: связь с часами через поддерживаемый Xiaomi SDK bridge без внешнего аккаунтного API, root и приватной базы Mi Fitness.';

  @override
  ConnectorLayer get layer => ConnectorLayer.xiaomiWearableSdk;

  @override
  bool get productionReady => false;

  @override
  bool get debugOnly => false;
}

class HaylouFitCloudSdkAdapter extends ConnectorAdapter {
  const HaylouFitCloudSdkAdapter();

  @override
  String get id => 'haylou_fitcloud_sdk';

  @override
  String get label => 'Haylou FitCloud SDK';

  @override
  String get description =>
      'Прямой Android L2-канал для Haylou/FitCloud часов через официальный FitCloud SDK: connect, latest health, history sync и battery без чтения приватной базы Haylou Fun.';

  @override
  ConnectorLayer get layer => ConnectorLayer.haylouFitCloudSdk;

  @override
  bool get productionReady => true;

  @override
  bool get debugOnly => false;
}

class VendorSdkAdapter extends ConnectorAdapter {
  const VendorSdkAdapter();

  @override
  String get id => 'vendor_sdk';

  @override
  String get label => 'Vendor SDK / BLE';

  @override
  String get description =>
      'Первый живой Android BLE/GATT bridge для реальных часов: pairing, inventory и попытка читать стандартные battery/heart-rate характеристики без root.';

  @override
  ConnectorLayer get layer => ConnectorLayer.vendorSdk;

  @override
  bool get productionReady => true;

  @override
  bool get debugOnly => false;
}

class InternalCompanionAdapter extends ConnectorAdapter {
  const InternalCompanionAdapter();

  @override
  String get id => 'internal_app';

  @override
  String get label => 'Internal App Bridge';

  @override
  String get description =>
      'Только для research/debug. Чтение внутреннего companion app не используется в production.';

  @override
  ConnectorLayer get layer => ConnectorLayer.internalCompanion;

  @override
  bool get productionReady => false;

  @override
  bool get debugOnly => true;
}
