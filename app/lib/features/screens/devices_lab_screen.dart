import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/discovered_device.dart';
import '../../core/models/forms.dart';
import '../../core/models/runtime_store_state.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/permission_gate_panel.dart';
import 'app_routes.dart';

class DevicesLabScreen extends BaseScreen {
  const DevicesLabScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  ScreenBranch get branch => ScreenBranch.control;

  @override
  String get title => 'Устройства и синхронизация';

  @override
  String get subtitle =>
      'Боевой экран устройств: здесь видны только реально добавленные часы или пустое состояние с явным предложением добавить устройство.';

  @override
  String get kicker => 'устройства';

  @override
  String get step => 'Устройства';

  @override
  ScreenDataMode resolveDataMode(AppController controller) {
    final activeDevice = controller.activeDevice;
    if (activeDevice == null) {
      return ScreenDataMode.real;
    }
    return activeDevice.isTestDevice
        ? ScreenDataMode.mixed
        : ScreenDataMode.real;
  }

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final platformLabel = controller.currentPlatformLabel;
    final permissions = controller.currentFlowPermissions;
    final hostDevices = controller.hostRuntimeDevices;
    final connectedDevices = controller.connectedDevices;
    final activeDevice = controller.activeDevice;
    final hasActiveRuntimeData = controller.hasRuntimeDataFor(activeDevice);
    final runtimeStore = controller.runtimeStore;
    final ward = controller.selectedWard;

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'текущий runtime',
          title: 'Что уже видно на $platformLabel',
          body:
              'Показываем только реальный runtime: хост-девайсы, реальные подключённые часы и статус синхронизации.',
          child: AppDisclosurePanel(
            title: 'Хост-устройства',
            body:
                'Это служебная сводка окружения. Она не подменяет реальные часы и не считается боевым источником данных.',
            initiallyExpanded: false,
            child: hostDevices.isEmpty
                ? const Text(
                    'Под это устройство хост-данные ещё не заведены.',
                    style: TextStyle(color: AppTokens.textSoft, height: 1.45),
                  )
                : adaptiveTileGrid(
                    columns: 3,
                    compactColumns: 1,
                    children: hostDevices
                        .map(
                          (host) => metricTile(
                            context: context,
                            label: '${host.name} · ${host.osVersion}',
                            value: host.status,
                            note: '${host.identifier}\n${host.note}',
                          ),
                        )
                        .toList(),
                  ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        PermissionGatePanel(
          platformLabel: platformLabel,
          permissions: permissions,
          onToggle: controller.togglePermissionGrant,
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'архитектура',
          title: 'Конструкции подключения',
          body:
              'L1 и L2 считаем боевыми путями. L3 показываем как research-only и не используем как основной продуктовый источник.',
          child: AppDisclosurePanel(
            title: 'L1 / L2 / L3',
            body:
                'Сами адаптеры остаются в системе всегда, но в UI устройств мы работаем только с реально подключёнными девайсами.',
            initiallyExpanded: false,
            child: Column(
              children: controller.adapters.map((adapter) {
                final isCurrent =
                    adapter.id == controller.deviceRuntime.selectedAdapterId;
                return Container(
                  margin: const EdgeInsets.only(bottom: AppTokens.space12),
                  padding: const EdgeInsets.all(AppTokens.space14),
                  decoration: BoxDecoration(
                    color: isCurrent
                        ? const Color(0x1F3C6660)
                        : Colors.white.withOpacity(0.72),
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    border: Border.all(
                      color: isCurrent ? AppTokens.accent : AppTokens.line,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    adapter.label,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppTokens.space12),
                                statusBadge(
                                  label: adapter.debugOnly
                                      ? 'research'
                                      : adapter.productionReady
                                          ? 'ready'
                                          : 'planned',
                                  tone: adapter.debugOnly
                                      ? AppBadgeTone.muted
                                      : adapter.productionReady
                                          ? isCurrent
                                              ? AppBadgeTone.online
                                              : AppBadgeTone.warn
                                          : AppBadgeTone.warn,
                                ),
                              ],
                            ),
                            const SizedBox(height: AppTokens.space8),
                            Text(
                              adapter.description,
                              style: const TextStyle(
                                color: AppTokens.textSoft,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'реальные устройства',
          title: connectedDevices.isEmpty
              ? 'Устройств пока нет'
              : 'Подключённые часы и трекеры',
          body: connectedDevices.isEmpty
              ? 'Список пуст. Добавь реальное устройство. Если сейчас ничего не найдено, открой окно добавления.'
              : 'Показываем только реально добавленные устройства. Тап по карточке делает устройство активным.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (connectedDevices.isEmpty) ...<Widget>[
                appInfoStrip(
                  context: context,
                  title: 'Нет добавленных устройств',
                  body:
                      'Сейчас приложение не видит ни одни часы. Нажми "Открыть окно добавления" и попробуй реальный scan/add flow.',
                  tone: AppPanelTone.soft,
                ),
              ] else
                Column(
                  children: connectedDevices
                      .map(
                        (device) => _ConnectedDeviceCard(
                          device: device,
                          selected: activeDevice?.deviceId == device.deviceId,
                          onTap: () =>
                              controller.activateDevice(device.deviceId),
                        ),
                      )
                      .toList(),
                ),
              const SizedBox(height: AppTokens.space12),
              actionButton(
                context: context,
                label: 'Открыть окно добавления',
                onPressed: () => _showAddDeviceSheet(
                  context: context,
                  controller: controller,
                  onNavigate: onNavigate,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: activeDevice == null
              ? AppPanelTone.soft
              : activeDevice.isTestDevice
                  ? AppPanelTone.soft
                  : AppPanelTone.accent,
          eyebrow: 'активное устройство',
          title: activeDevice?.watchModel ?? 'Добавьте устройство',
          body: activeDevice == null
              ? 'Реального устройства ещё нет. До первого добавления и синхронизации боевые данные не показываем.'
              : '${activeDevice.adapterLabel} · ${activeDevice.layerLabel}',
          child: activeDevice == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    appInfoStrip(
                      context: context,
                      title: 'Что делать дальше',
                      body:
                          'Открой окно добавления, затем перейди к форме подключения и выполни первую синхронизацию.',
                      tone: AppPanelTone.soft,
                    ),
                    const SizedBox(height: AppTokens.space12),
                    actionButton(
                      context: context,
                      label: 'Перейти к подключению',
                      onPressed: () => onNavigate(AppRoutes.connect),
                      tone: AppActionTone.secondary,
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space8,
                      children: <Widget>[
                        statusBadge(
                          label: activeDevice.isConnected
                              ? 'connected'
                              : 'offline',
                          tone: activeDevice.isConnected
                              ? AppBadgeTone.online
                              : AppBadgeTone.critical,
                        ),
                        if (activeDevice.isTestDevice)
                          statusBadge(
                            label: 'test',
                            tone: AppBadgeTone.muted,
                          ),
                        statusBadge(
                          label: activeDevice.platform.isEmpty
                              ? platformLabel
                              : activeDevice.platform,
                          tone: AppBadgeTone.muted,
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.space14),
                    detailRow(label: 'Статус', value: activeDevice.statusText),
                    detailRow(
                      label: 'Firmware',
                      value: activeDevice.firmwareVersion.isEmpty
                          ? 'ещё не получено'
                          : activeDevice.firmwareVersion,
                    ),
                    detailRow(
                      label: 'BLE / имя',
                      value: activeDevice.bluetoothName.isEmpty
                          ? 'ещё не получено'
                          : activeDevice.bluetoothName,
                    ),
                    detailRow(
                      label: 'Companion app',
                      value: activeDevice.companionApp.isEmpty
                          ? 'не задан'
                          : activeDevice.companionApp,
                    ),
                    detailRow(
                      label: 'Добавлено',
                      value:
                          formatRuntimeTimestampLabel(activeDevice.addedAtIso),
                    ),
                    detailRow(
                      label: 'Последний sync',
                      value: formatRuntimeTimestampLabel(
                          activeDevice.lastSyncAtIso),
                    ),
                    detailRow(
                      label: 'Последняя BLE-сессия',
                      value: formatRuntimeTimestampLabel(
                          activeDevice.lastBleSessionAtIso),
                    ),
                    detailRow(
                      label: 'GATT inventory',
                      value: activeDevice.hasGattInventory
                          ? '${activeDevice.gattServiceCount} services / ${activeDevice.gattCharacteristicCount} characteristics'
                          : 'ещё не снимался',
                    ),
                    appInfoStrip(
                      context: context,
                      title: 'Нормальная свежесть данных',
                      body: controller.currentFreshnessTarget,
                      tone: activeDevice.isTestDevice
                          ? AppPanelTone.soft
                          : AppPanelTone.accent,
                    ),
                    const SizedBox(height: AppTokens.space12),
                    AppDisclosurePanel(
                      title: 'Как получить свежие данные сейчас',
                      body:
                          'Короткий план действий: реальное устройство, companion app и ручной sync внутри приложения.',
                      initiallyExpanded: true,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          appStepList(
                            items: controller.currentSyncNowSteps,
                            ordered: true,
                          ),
                          adaptiveTileGrid(
                            compactColumns: 1,
                            children: <Widget>[
                              actionButton(
                                context: context,
                                label: controller.isSyncingWard
                                    ? 'Обновляем: ${(controller.wardSyncProgress * 100).round()}%'
                                    : 'Запросить sync сейчас',
                                onPressed: controller.isSyncingWard
                                    ? null
                                    : controller.refreshSelectedWard,
                              ),
                              actionButton(
                                context: context,
                                label: 'Открыть подключение',
                                tone: AppActionTone.secondary,
                                onPressed: () => onNavigate(AppRoutes.connect),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space12),
                    AppDisclosurePanel(
                      title: 'Как понять, что sync прошёл',
                      body:
                          'Сверяем не только общий статус, но и факт появления новых runtime-данных.',
                      initiallyExpanded: false,
                      child:
                          appStepList(items: controller.currentFreshnessChecks),
                    ),
                    const SizedBox(height: AppTokens.space12),
                    AppDisclosurePanel(
                      title: 'Если данные старые или не приходят',
                      body:
                          'Этот блок нужен, когда устройство есть, но обновления давно не было.',
                      initiallyExpanded: false,
                      child: appStepList(
                        items: controller.currentTroubleshooting,
                      ),
                    ),
                    const SizedBox(height: AppTokens.space12),
                    actionButton(
                      context: context,
                      label: 'Открыть BLE-сессию',
                      tone: AppActionTone.secondary,
                      onPressed: activeDevice.isTestDevice
                          ? null
                          : controller.openActiveBleSession,
                    ),
                    const SizedBox(height: AppTokens.space10),
                    actionButton(
                      context: context,
                      label: 'Проверить статус Bluetooth',
                      tone: AppActionTone.ghost,
                      onPressed: activeDevice.isTestDevice
                          ? null
                          : controller.refreshActiveDeviceRuntimeState,
                    ),
                    const SizedBox(height: AppTokens.space10),
                    actionButton(
                      context: context,
                      label: 'Запустить pairing',
                      tone: AppActionTone.ghost,
                      onPressed: activeDevice.isTestDevice
                          ? null
                          : controller.pairActiveDevice,
                    ),
                    if (activeDevice.hasGattInventory) ...<Widget>[
                      const SizedBox(height: AppTokens.space12),
                      AppDisclosurePanel(
                        title: 'GATT services и characteristics',
                        body:
                            'Это живой технический снимок устройства после последней BLE-сессии. Он нужен для разбора Haylou bridge и следующих витальных запросов.',
                        initiallyExpanded: false,
                        child: _GattInventoryList(
                          services: activeDevice.gattServices,
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'текущий runtime summary',
          title: activeDevice == null || !hasActiveRuntimeData
              ? 'Боевых данных пока нет'
              : 'Последний подтверждённый срез',
          body: activeDevice == null || !hasActiveRuntimeData
              ? 'После первого реального sync здесь появятся vitals, геоданные и состояние очереди.'
              : 'Summary читается из локального runtime и обновляется после sync/ack.',
          child: activeDevice == null || !hasActiveRuntimeData
              ? appInfoStrip(
                  context: context,
                  title: activeDevice == null
                      ? 'Ждём первое реальное обновление'
                      : 'Устройство добавлено, но живых данных ещё нет',
                  body:
                      'Сначала добавь устройство, затем выполни первый живой sync. Пока этого не произошло, продуктовый экран не рисует фиктивные device-метрики.',
                  tone: AppPanelTone.soft,
                )
              : Column(
                  children: <Widget>[
                    adaptiveTileGrid(
                      columns: 3,
                      compactColumns: 1,
                      children: <Widget>[
                        metricTile(
                          context: context,
                          label: 'Pulse',
                          value: '${ward.lastPulse} bpm',
                          note: ward.syncAge,
                        ),
                        metricTile(
                          context: context,
                          label: 'SpO2',
                          value: '${ward.spo2}%',
                          note: runtimeStore.lastAckLabel,
                        ),
                        metricTile(
                          context: context,
                          label: 'Battery',
                          value: _batteryLabel(activeDevice.batteryPct),
                          note: activeDevice.isTestDevice
                              ? 'test device'
                              : 'активное устройство',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.space12),
                    detailRow(
                      label: 'Pending vitals',
                      value: '${runtimeStore.pendingVitalCount}',
                    ),
                    detailRow(
                      label: 'Pending locations',
                      value: '${runtimeStore.pendingLocationCount}',
                    ),
                    detailRow(
                      label: 'Последний queue',
                      value: runtimeStore.lastQueuedLabel,
                    ),
                    detailRow(
                      label: 'Последний ack',
                      value: runtimeStore.lastAckLabel,
                    ),
                  ],
                ),
        ),
        const SizedBox(height: AppTokens.space14),
        adaptiveTileGrid(
          compactColumns: 1,
          children: <Widget>[
            actionButton(
              context: context,
              label: 'Открыть окно добавления',
              onPressed: () => _showAddDeviceSheet(
                context: context,
                controller: controller,
                onNavigate: onNavigate,
              ),
            ),
            actionButton(
              context: context,
              label: activeDevice == null
                  ? 'Перейти к подключению'
                  : 'Открыть подключение',
              tone: AppActionTone.secondary,
              onPressed: () => onNavigate(AppRoutes.connect),
            ),
            if (activeDevice != null)
              actionButton(
                context: context,
                label: 'Открыть монитор',
                tone: AppActionTone.ghost,
                onPressed: () => onNavigate(AppRoutes.monitor),
              ),
          ],
        ),
      ],
    );
  }

  Future<void> _showAddDeviceSheet({
    required BuildContext context,
    required AppController controller,
    required ValueChanged<String> onNavigate,
  }) async {
    var isScanning = false;
    DeviceScanResult? scanResult;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            Future<void> runScan() async {
              setState(() {
                isScanning = true;
              });
              final result = await controller.startDeviceScan();
              if (context.mounted) {
                setState(() {
                  isScanning = false;
                  scanResult = result;
                });
              }
            }

            final devices = scanResult?.devices ?? const <DiscoveredDevice>[];
            final missingPermissions =
                scanResult?.missingPermissions ?? const <String>[];

            return FractionallySizedBox(
              heightFactor: 0.92,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(AppTokens.space14),
                  child: Material(
                    color: Colors.transparent,
                    child: Column(
                      children: <Widget>[
                        Container(
                          width: 44,
                          height: 5,
                          margin: const EdgeInsets.only(
                            top: 10,
                            bottom: AppTokens.space12,
                          ),
                          decoration: BoxDecoration(
                            color: AppTokens.lineStrong,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        Expanded(
                          child: SingleChildScrollView(
                            padding: const EdgeInsets.only(
                              bottom: AppTokens.space10,
                            ),
                            child: appPanel(
                              context: context,
                              eyebrow: 'добавление',
                              title: 'Добавить устройство',
                              body:
                                  'Это единственное место, где можно запускать scan/add flow. В боевом режиме сюда попадают только реальные устройства.',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  appInfoStrip(
                                    context: context,
                                    title: 'Сканирование',
                                    body: isScanning
                                        ? 'Идёт поиск реальных устройств рядом с телефоном...'
                                        : _scanSheetMessage(scanResult),
                                    tone: AppPanelTone.soft,
                                  ),
                                  const SizedBox(height: AppTokens.space12),
                                  actionButton(
                                    context: context,
                                    label: isScanning
                                        ? 'Сканирование...'
                                        : 'Сканировать реальные устройства',
                                    onPressed: isScanning ? null : runScan,
                                  ),
                                  if (scanResult?.status ==
                                      DeviceScanStatus.bluetoothDisabled) ...<Widget>[
                                    const SizedBox(height: AppTokens.space10),
                                    actionButton(
                                      context: context,
                                      label: 'Открыть Bluetooth',
                                      tone: AppActionTone.secondary,
                                      onPressed:
                                          controller.openBluetoothSettings,
                                    ),
                                  ],
                                  if (missingPermissions.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: AppTokens.space10),
                                    appInfoStrip(
                                      context: context,
                                      title: 'Не хватает системных разрешений',
                                      body: missingPermissions.join(', '),
                                      tone: AppPanelTone.soft,
                                    ),
                                  ],
                                  if (devices.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: AppTokens.space12),
                                    const Text(
                                      'Найденные устройства',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: AppTokens.text,
                                      ),
                                    ),
                                    const SizedBox(height: AppTokens.space10),
                                    ListView.separated(
                                      shrinkWrap: true,
                                      physics:
                                          const NeverScrollableScrollPhysics(),
                                      itemCount: devices.length,
                                      separatorBuilder: (_, __) =>
                                          const SizedBox(
                                        height: AppTokens.space10,
                                      ),
                                      itemBuilder: (context, index) {
                                        final device = devices[index];
                                        return _DiscoveredDeviceCard(
                                          device: device,
                                          onAdd: () async {
                                            Navigator.of(sheetContext).pop();
                                            await controller
                                                .addScannedDevice(device);
                                          },
                                          onPairAndAdd: () async {
                                            Navigator.of(sheetContext).pop();
                                            await controller
                                                .pairDiscoveredDevice(device);
                                          },
                                        );
                                      },
                                    ),
                                  ],
                                  const SizedBox(height: AppTokens.space10),
                                  actionButton(
                                    context: context,
                                    label: 'Открыть форму подключения',
                                    tone: AppActionTone.secondary,
                                    onPressed: () {
                                      Navigator.of(sheetContext).pop();
                                      onNavigate(AppRoutes.connect);
                                    },
                                  ),
                                  if (controller.canAddTestDevice &&
                                      scanResult != null &&
                                      !scanResult!.hasDevices) ...<Widget>[
                                    const SizedBox(height: AppTokens.space10),
                                    actionButton(
                                      context: context,
                                      label: 'Добавить тестовое устройство',
                                      tone: AppActionTone.ghost,
                                      onPressed: () async {
                                        Navigator.of(sheetContext).pop();
                                        await controller.addTestDeviceForDebug();
                                      },
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _ConnectedDeviceCard extends StatelessWidget {
  const _ConnectedDeviceCard({
    required this.device,
    required this.selected,
    required this.onTap,
  });

  final DeviceBinding device;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space12),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppTokens.space16),
            decoration: BoxDecoration(
              color: selected
                  ? const Color(0x1F516B7B)
                  : Colors.white.withOpacity(0.72),
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              border: Border.all(
                color: selected ? AppTokens.control : AppTokens.line,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            device.watchModel,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppTokens.space8),
                          Text(
                            '${device.adapterLabel} · ${device.layerLabel}',
                            style: const TextStyle(
                              color: AppTokens.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.space12),
                    statusBadge(
                      label: device.isTestDevice ? 'test' : 'real',
                      tone: device.isTestDevice
                          ? AppBadgeTone.muted
                          : AppBadgeTone.online,
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space10),
                Text(
                  device.statusText,
                  style: const TextStyle(
                    color: AppTokens.textSoft,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                detailRow(
                    label: 'BLE', value: _safeValue(device.bluetoothName)),
                detailRow(
                  label: 'Battery',
                  value: _batteryLabel(device.batteryPct),
                ),
                detailRow(
                  label: 'Соединение',
                  value:
                      device.isConnected ? 'connected' : 'ожидает соединения',
                ),
                detailRow(
                  label: 'Последний sync',
                  value: formatRuntimeTimestampLabel(device.lastSyncAtIso),
                ),
                detailRow(
                  label: 'GATT',
                  value: device.hasGattInventory
                      ? '${device.gattServiceCount} / ${device.gattCharacteristicCount}'
                      : 'ещё не снимался',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DiscoveredDeviceCard extends StatelessWidget {
  const _DiscoveredDeviceCard({
    required this.device,
    required this.onAdd,
    required this.onPairAndAdd,
  });

  final DiscoveredDevice device;
  final VoidCallback onAdd;
  final VoidCallback onPairAndAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.72),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppTokens.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  device.displayName,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.text,
                  ),
                ),
              ),
              statusBadge(
                label: 'BLE',
                tone: AppBadgeTone.online,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space8),
          detailRow(label: 'MAC', value: _safeValue(device.address)),
          detailRow(
            label: 'RSSI',
            value: device.rssi == null ? 'не получен' : '${device.rssi} dBm',
          ),
          detailRow(
            label: 'Bonded',
            value: device.isBonded ? 'да' : 'нет',
          ),
          detailRow(
            label: 'Connected',
            value: device.isConnected ? 'да' : 'нет',
          ),
          detailRow(
            label: 'Connectable',
            value: device.isConnectable == null
                ? 'неизвестно'
                : device.isConnectable!
                    ? 'да'
                    : 'нет',
          ),
          detailRow(
            label: 'Замечено',
            value: formatRuntimeTimestampLabel(device.seenAtIso),
          ),
          const SizedBox(height: AppTokens.space10),
          adaptiveTileGrid(
            compactColumns: 1,
            children: <Widget>[
              actionButton(
                context: context,
                label: 'Спарить и добавить',
                onPressed: onPairAndAdd,
              ),
              actionButton(
                context: context,
                label: 'Добавить без pairing',
                onPressed: onAdd,
                tone: AppActionTone.secondary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GattInventoryList extends StatelessWidget {
  const _GattInventoryList({
    required this.services,
  });

  final List<DeviceGattService> services;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: services
          .map(
            (service) => Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: AppTokens.space10),
              padding: const EdgeInsets.all(AppTokens.space12),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.64),
                borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                border: Border.all(color: AppTokens.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          service.uuid,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: AppTokens.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppTokens.space8),
                      statusBadge(
                        label: service.isPrimary ? 'primary' : 'secondary',
                        tone: service.isPrimary
                            ? AppBadgeTone.online
                            : AppBadgeTone.muted,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.space8),
                  Text(
                    '${service.characteristicCount} characteristics',
                    style: const TextStyle(
                      color: AppTokens.textSoft,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  ...service.characteristics.map(
                    (characteristic) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space8),
                      child: Text(
                        '${characteristic.uuid} · ${characteristic.propertiesLabel}',
                        style: const TextStyle(
                          color: AppTokens.textSoft,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(growable: false),
    );
  }
}

String _scanSheetMessage(DeviceScanResult? result) {
  if (result == null) {
    return 'Нажми кнопку ниже, чтобы запустить поиск реальных устройств.';
  }

  if (result.message.trim().isNotEmpty) {
    return result.message;
  }

  return switch (result.status) {
    DeviceScanStatus.ok => result.hasDevices
        ? 'Сканирование завершено. Выбери устройство ниже.'
        : 'Сканирование завершено. Реальных устройств рядом не найдено.',
    DeviceScanStatus.permissionsRequired =>
      'Android не дал системные BLE-разрешения. Выдай их и повтори сканирование.',
    DeviceScanStatus.bluetoothDisabled =>
      'Bluetooth выключен. Включи его и повтори сканирование.',
    DeviceScanStatus.unsupported =>
      'На этой платформе реальный BLE-скан пока не доступен.',
    DeviceScanStatus.error => 'Сканирование завершилось ошибкой.',
  };
}

String _batteryLabel(int batteryPct) {
  return batteryPct > 0 ? '$batteryPct%' : 'ещё не получено';
}

String _safeValue(String value) {
  return value.trim().isEmpty ? 'ещё не получено' : value.trim();
}
