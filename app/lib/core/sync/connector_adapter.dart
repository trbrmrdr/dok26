enum ConnectorLayer { healthLayer, vendorSdk, internalCompanion }

class ConnectorRegistry {
  static const List<ConnectorAdapter> items = <ConnectorAdapter>[
    HealthLayerAdapter(),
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
