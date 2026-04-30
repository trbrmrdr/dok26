import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/device_debug.dart';
import '../../core/models/discovered_device.dart';
import '../../core/models/forms.dart';
import '../../core/models/watch_device_rules.dart';
import '../../core/models/watch_diagnostics.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/layer_ui.dart';

class WatchScreen extends BaseScreen {
  const WatchScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'Часы';

  @override
  String get subtitle =>
      'Компактный список устройств, live-действия и debug-путь по L1/L2/L3 без отдельного экрана устройств.';

  @override
  String get kicker => 'watch debug';

  @override
  String get step => 'Часы';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final devices = controller.realConnectedDevices;
    final active = controller.activeDevice?.isTestDevice == true
        ? null
        : controller.activeDevice;
    final deviceEvents = controller.recentTimelineEntries
        .where((item) => item.kind == RuntimeTimelineKind.device)
        .toList(growable: false);
    final integrationSummary = controller.watchIntegrationSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        layerSection(
          context: context,
          title: 'Слой часов',
          subtitle:
              'Основные действия для теста watch/runtime: scan, pairing, BLE session, sync и collector status.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppTokens.space10,
                runSpacing: AppTokens.space10,
                children: <Widget>[
                  layerTag(controller.collectorModeLabel),
                  layerTag(
                    controller.runtimeServiceCollectionLabel,
                    background: controller.headlessRuntimeOwnsCollection
                        ? const Color(0x1446725F)
                        : controller.platformRuntime.runtimeServiceActive
                            ? const Color(0x148A6A53)
                            : const Color(0x14A55346),
                    foreground: controller.headlessRuntimeOwnsCollection
                        ? AppTokens.success
                        : controller.platformRuntime.runtimeServiceActive
                            ? AppTokens.control
                            : AppTokens.critical,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              Wrap(
                spacing: AppTokens.space10,
                runSpacing: AppTokens.space10,
                children: <Widget>[
                  layerActionButton(
                    label: 'Добавить / сканировать',
                    onPressed: () => _showAddDeviceSheet(
                      context: context,
                      controller: controller,
                    ),
                    expand: false,
                  ),
                  layerActionButton(
                    label: 'Открыть Bluetooth',
                    onPressed: controller.openBluetoothSettings,
                    tone: LayerButtonTone.outline,
                    expand: false,
                  ),
                  layerActionButton(
                    label: controller.isSyncingWard
                        ? 'Проверка ${(controller.wardSyncProgress * 100).round()}%'
                        : 'Автопроверка часов',
                    onPressed: controller.isSyncingWard
                        ? null
                        : controller.runWatchIntegrationCheck,
                    tone: LayerButtonTone.subtle,
                    expand: false,
                  ),
                  layerActionButton(
                    label: 'Найти и показать рядом',
                    onPressed: () => _showAddDeviceSheet(
                      context: context,
                      controller: controller,
                      autoStart: true,
                    ),
                    tone: LayerButtonTone.outline,
                    expand: false,
                  ),
                ],
              ),
              if (controller.currentPlatform ==
                  DebugPlatform.android) ...<Widget>[
                const SizedBox(height: AppTokens.space12),
                layerGroup(<Widget>[
                  layerTile(
                    title: 'Health Connect',
                    subtitle: controller.healthConnectStatusMessage,
                    trailing: controller.healthConnectStatusLabel,
                  ),
                  layerTile(
                    title: 'Доступы Health Connect',
                    subtitle: controller.healthConnectPermissionMessage,
                    trailing: controller.healthConnectPermissionLabel,
                  ),
                  if (controller.latestHealthSourceLabel != null ||
                      controller.latestStepsValue != null)
                    layerTile(
                      title: 'Последний Health Connect пакет',
                      subtitle: <String>[
                        if (controller.latestHealthSourceLabel != null)
                          'Источник: ${controller.latestHealthSourceLabel}',
                        if (controller.latestStepsValue != null)
                          'Steps: ${controller.latestStepsValue}',
                      ].join('\n'),
                      trailing: controller.latestMeasuredLabel,
                    ),
                ]),
                const SizedBox(height: AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space10,
                  runSpacing: AppTokens.space10,
                  children: <Widget>[
                    if (active == null && controller.hasHealthConnectAvailable)
                      layerActionButton(
                        label: 'Sync Health Connect now',
                        onPressed: controller.refreshSelectedWard,
                        expand: false,
                      ),
                    if (controller.canRequestHealthConnectPermissions)
                      layerActionButton(
                        label: 'Дать доступ',
                        onPressed: () => controller.handlePermissionAction(
                          'android.health_connect',
                        ),
                        expand: false,
                      ),
                    if (controller.healthConnectSettingsAvailable)
                      layerActionButton(
                        label: controller.healthConnectProviderUpdateRequired ||
                                !controller.hasHealthConnectInstalled
                            ? 'Установить / открыть Health Connect'
                            : 'Открыть Health Connect',
                        onPressed: controller.openHealthConnectSettings,
                        tone: LayerButtonTone.outline,
                        expand: false,
                      ),
                    if (controller.healthConnectManageAccessAvailable)
                      layerActionButton(
                        label: 'Manage access',
                        onPressed: controller.openHealthConnectManageAccess,
                        tone: LayerButtonTone.subtle,
                        expand: false,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        _watchLayersSection(
          context: context,
          controller: controller,
          active: active,
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: integrationSummary.title,
          subtitle: integrationSummary.subtitle,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppTokens.space10,
                runSpacing: AppTokens.space10,
                children: <Widget>[
                  _integrationStatusTag(
                    integrationSummary.statusLabel,
                    integrationSummary.status,
                  ),
                  layerTag(
                    '${integrationSummary.passedCount}/${integrationSummary.checks.length} OK',
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              layerGroup(
                integrationSummary.checks
                    .map(
                      (check) => layerTile(
                        title: check.title,
                        subtitle: check.detail,
                        trailingWidget: _integrationStatusTag(
                          check.statusLabel,
                          check.status,
                        ),
                      ),
                    )
                    .toList(growable: false),
              ),
              const SizedBox(height: AppTokens.space12),
              layerActionButton(
                label: controller.isSyncingWard
                    ? 'Проверка ${(controller.wardSyncProgress * 100).round()}%'
                    : 'Проверить всё',
                onPressed: controller.isSyncingWard
                    ? null
                    : controller.runWatchIntegrationCheck,
                expand: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Активное устройство',
          subtitle: active == null
              ? controller.hasHealthConnectAvailable
                  ? 'BLE-часы не выбраны. Можно работать через системный Health Connect path.'
                  : 'Пока ни одни часы не выбраны.'
              : '${active.watchModel} · ${active.adapterLabel} · ${active.layerLabel}',
          child: active == null
              ? Text(
                  controller.hasHealthConnectAvailable
                      ? 'Если Mi Fitness или Haylou Fun уже синхронизируют данные в Health Connect, можно запускать system-only sync даже без BLE-подключения часов внутри приложения.'
                      : 'Добавьте реальные часы через scan/add flow и раскройте их ниже.',
                  style: const TextStyle(color: AppTokens.textSoft),
                )
              : Column(
                  children: <Widget>[
                    layerGroup(<Widget>[
                      layerTile(
                        title: 'Состояние',
                        subtitle: active.statusText,
                        trailing: controller.activeDeviceConnectionLabel,
                      ),
                      layerTile(
                        title: 'Последний sync',
                        subtitle: controller.latestSyncedLabel,
                        trailing: active.batteryPct > 0
                            ? '${active.batteryPct}%'
                            : 'battery ?',
                      ),
                      layerTile(
                        title: 'GATT inventory',
                        subtitle: active.hasGattInventory
                            ? '${active.gattServiceCount} services / ${active.gattCharacteristicCount} characteristics'
                            : 'ещё не снимался',
                        trailing: active.platform,
                      ),
                      layerTile(
                        title: 'Companion app',
                        subtitle: active.companionApp.isEmpty
                            ? 'не задан'
                            : active.companionApp,
                        trailing: controller.currentPlatformLabel,
                      ),
                    ]),
                    const SizedBox(height: AppTokens.space12),
                    Wrap(
                      spacing: AppTokens.space10,
                      runSpacing: AppTokens.space10,
                      children: <Widget>[
                        layerActionButton(
                          label: 'Refresh runtime',
                          onPressed: controller.refreshActiveDeviceRuntimeState,
                          tone: LayerButtonTone.outline,
                          expand: false,
                        ),
                        layerActionButton(
                          label: 'Pair',
                          onPressed: controller.pairActiveDevice,
                          tone: LayerButtonTone.subtle,
                          expand: false,
                        ),
                        layerActionButton(
                          label: 'BLE session',
                          onPressed: controller.openActiveBleSession,
                          tone: LayerButtonTone.subtle,
                          expand: false,
                        ),
                        layerActionButton(
                          label: controller.isSyncingWard
                              ? 'Sync ${(controller.wardSyncProgress * 100).round()}%'
                              : 'Sync now',
                          onPressed: controller.isSyncingWard
                              ? null
                              : controller.refreshSelectedWard,
                          expand: false,
                        ),
                      ],
                    ),
                    if (controller.isSyncingWard) ...<Widget>[
                      const SizedBox(height: AppTokens.space12),
                      LinearProgressIndicator(
                        value: controller.wardSyncProgress,
                        minHeight: 8,
                        backgroundColor: AppTokens.line,
                        color: AppTokens.accent,
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          controller.wardSyncStatus,
                          style: const TextStyle(
                            color: AppTokens.textSoft,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerMiniChart(
          context: context,
          title: 'Pulse history',
          values: controller.pulseSeriesForSelectedWard(),
          emptyLabel: 'Vitals по активным часам ещё не появились.',
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Список часов',
          subtitle:
              'Компактный список устройств. При раскрытии карточки устройство становится активным.',
          child: devices.isEmpty
              ? const Text(
                  'Реальные устройства пока не добавлены.',
                  style: TextStyle(color: AppTokens.textSoft),
                )
              : Column(
                  children: List<Widget>.generate(devices.length, (index) {
                    final device = devices[index];
                    final isActive = active?.deviceId == device.deviceId;
                    return Column(
                      children: <Widget>[
                        _WatchExpansionTile(
                          controller: controller,
                          device: device,
                          isActive: isActive,
                        ),
                        if (index != devices.length - 1)
                          const Divider(color: AppTokens.line),
                      ],
                    );
                  }),
                ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Логи связи с часами',
          subtitle:
              'Последние device-state события и состояния синхронизации, которые уже записаны локально.',
          child: deviceEvents.isEmpty
              ? const Text(
                  'Device-state событий пока нет.',
                  style: TextStyle(color: AppTokens.textSoft),
                )
              : layerGroup(
                  deviceEvents
                      .map(
                        (item) => layerTile(
                          title: item.title,
                          subtitle:
                              '${item.subtitle}\n${controller.formatTimestampLabel(item.measuredAtIso)}${item.qualityLabel == null ? '' : '\n${item.qualityLabel!}'}',
                        ),
                      )
                      .toList(growable: false),
                ),
        ),
      ],
    );
  }

  Future<void> _showAddDeviceSheet({
    required BuildContext context,
    required AppController controller,
    bool autoStart = false,
  }) async {
    var isScanning = false;
    var autoScanStarted = false;
    DeviceScanResult? scanResult;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            Future<void> runScan() async {
              setSheetState(() {
                isScanning = true;
              });
              final result = await controller.startDeviceScan();
              if (context.mounted) {
                setSheetState(() {
                  isScanning = false;
                  scanResult = result;
                });
              }
            }

            if (autoStart &&
                !autoScanStarted &&
                !isScanning &&
                scanResult == null) {
              autoScanStarted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (context.mounted) {
                  unawaited(runScan());
                }
              });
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
                    borderRadius: BorderRadius.circular(AppTokens.radiusXl),
                    color: AppTokens.surfaceStrong,
                    child: Padding(
                      padding: const EdgeInsets.all(AppTokens.space18),
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Center(
                              child: Container(
                                width: 44,
                                height: 5,
                                margin: const EdgeInsets.only(
                                    bottom: AppTokens.space16),
                                decoration: BoxDecoration(
                                  color: AppTokens.lineStrong,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                              ),
                            ),
                            layerSection(
                              context: context,
                              title: 'Добавление часов',
                              subtitle:
                                  'Реальный scan/add flow. Для production дальше можно оставить system/vendor путь без тяжёлого кастомного мастера.',
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    isScanning
                                        ? 'Идёт поиск реальных BLE-устройств...'
                                        : _scanSheetMessage(scanResult),
                                    style: const TextStyle(
                                      color: AppTokens.textSoft,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: AppTokens.space12),
                                  layerActionButton(
                                    label: isScanning
                                        ? 'Сканирование...'
                                        : 'Сканировать реальные устройства',
                                    onPressed: isScanning ? null : runScan,
                                  ),
                                  if (missingPermissions
                                      .isNotEmpty) ...<Widget>[
                                    const SizedBox(height: AppTokens.space12),
                                    Text(
                                      'Не хватает разрешений: ${missingPermissions.join(', ')}',
                                      style: const TextStyle(
                                        color: AppTokens.warning,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                  if (devices.isNotEmpty) ...<Widget>[
                                    const SizedBox(height: AppTokens.space16),
                                    layerGroup(
                                      devices
                                          .map(
                                            (device) => layerTile(
                                              title: device.displayName,
                                              subtitle:
                                                  'MAC ${device.address} · RSSI ${device.rssi ?? 0} dBm · bonded ${device.isBonded ? 'да' : 'нет'}',
                                              trailingWidget: Wrap(
                                                spacing: AppTokens.space8,
                                                children: <Widget>[
                                                  layerActionButton(
                                                    label: 'Pair',
                                                    onPressed: () async {
                                                      Navigator.of(sheetContext)
                                                          .pop();
                                                      await controller
                                                          .pairDiscoveredDevice(
                                                              device);
                                                    },
                                                    tone:
                                                        LayerButtonTone.subtle,
                                                    expand: false,
                                                  ),
                                                  layerActionButton(
                                                    label: 'Add',
                                                    onPressed: () async {
                                                      Navigator.of(sheetContext)
                                                          .pop();
                                                      await controller
                                                          .addScannedDevice(
                                                              device);
                                                    },
                                                    tone:
                                                        LayerButtonTone.outline,
                                                    expand: false,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          )
                                          .toList(growable: false),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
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

  Widget _watchLayersSection({
    required BuildContext context,
    required AppController controller,
    required DeviceBinding? active,
  }) {
    final adapters = controller.adapters;
    final activeAdapterId = active?.adapterId;
    final selectedAdapterId = controller.selectedAdapterId;

    return layerSection(
      context: context,
      title: 'Слои подключения',
      subtitle:
          'Все watch-слои видны здесь. Для активных часов можно переключить слой, затем запустить sync или общую автопроверку.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          layerGroup(
            adapters.map((adapter) {
              final isActiveLayer = activeAdapterId == adapter.id;
              final isSelectedLayer = selectedAdapterId == adapter.id;
              final canUseForActive = active != null && !active.isTestDevice;
              return layerTile(
                title: adapter.label,
                subtitle: '${adapter.id}\n${adapter.description}',
                trailingWidget: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Wrap(
                      spacing: AppTokens.space8,
                      runSpacing: AppTokens.space8,
                      alignment: WrapAlignment.end,
                      children: <Widget>[
                        if (isActiveLayer)
                          layerTag(
                            'active',
                            background: const Color(0x1446725F),
                            foreground: AppTokens.success,
                          )
                        else if (isSelectedLayer)
                          layerTag('selected'),
                        layerTag(
                          adapter.productionReady ? 'ready' : 'pending',
                          background: adapter.productionReady
                              ? const Color(0x1446725F)
                              : const Color(0x148A6A53),
                          foreground: adapter.productionReady
                              ? AppTokens.success
                              : AppTokens.control,
                        ),
                        if (adapter.debugOnly)
                          layerTag(
                            'debug',
                            background: const Color(0x14A55346),
                            foreground: AppTokens.critical,
                          ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.space8),
                    layerActionButton(
                      label: canUseForActive ? 'Включить' : 'Выбрать',
                      onPressed: () => canUseForActive
                          ? controller.switchActiveDeviceAdapter(adapter.id)
                          : controller.selectAdapter(adapter.id),
                      tone: isActiveLayer
                          ? LayerButtonTone.subtle
                          : LayerButtonTone.outline,
                      expand: false,
                    ),
                  ],
                ),
                onTap: () => canUseForActive
                    ? controller.switchActiveDeviceAdapter(adapter.id)
                    : controller.selectAdapter(adapter.id),
              );
            }).toList(growable: false),
          ),
          const SizedBox(height: AppTokens.space12),
          Wrap(
            spacing: AppTokens.space10,
            runSpacing: AppTokens.space10,
            children: <Widget>[
              layerActionButton(
                label: controller.isSyncingWard
                    ? 'Проверка ${(controller.wardSyncProgress * 100).round()}%'
                    : 'Проверить всё',
                onPressed: controller.isSyncingWard
                    ? null
                    : controller.runWatchIntegrationCheck,
                expand: false,
              ),
              layerActionButton(
                label: active == null
                    ? 'Health sync'
                    : WatchDeviceRules.syncButtonLabelForAdapter(
                        active.adapterId,
                      ),
                onPressed: controller.isSyncingWard
                    ? null
                    : controller.refreshSelectedWard,
                tone: LayerButtonTone.subtle,
                expand: false,
              ),
              layerActionButton(
                label: 'Список рядом',
                onPressed: () => _showAddDeviceSheet(
                  context: context,
                  controller: controller,
                  autoStart: true,
                ),
                tone: LayerButtonTone.outline,
                expand: false,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WatchExpansionTile extends StatelessWidget {
  const _WatchExpansionTile({
    required this.controller,
    required this.device,
    required this.isActive,
  });

  final AppController controller;
  final DeviceBinding device;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return ExpansionTile(
      tilePadding: EdgeInsets.zero,
      childrenPadding: EdgeInsets.zero,
      onExpansionChanged: (expanded) {
        if (expanded) {
          controller.activateDevice(device.deviceId);
        }
      },
      title: Text(
        device.watchModel,
        style: const TextStyle(
          color: AppTokens.text,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        '${device.adapterLabel} · ${device.layerLabel}',
        style: const TextStyle(color: AppTokens.textSoft),
      ),
      trailing: layerTag(
        isActive ? 'active' : (device.isConnected ? 'connected' : 'offline'),
        background: isActive
            ? const Color(0x14516B7B)
            : device.isConnected
                ? const Color(0x1446725F)
                : const Color(0x14A55346),
        foreground: isActive
            ? AppTokens.control
            : device.isConnected
                ? AppTokens.success
                : AppTokens.critical,
      ),
      children: <Widget>[
        layerGroup(<Widget>[
          layerTile(
            title: 'Статус',
            subtitle: device.statusText,
            trailing:
                device.batteryPct > 0 ? '${device.batteryPct}%' : 'battery ?',
          ),
          layerTile(
            title: 'Последний sync',
            subtitle: controller.formatTimestampLabel(device.lastSyncAtIso),
          ),
          layerTile(
            title: 'BLE / companion',
            subtitle: device.bluetoothName.isEmpty
                ? device.companionApp
                : '${device.bluetoothName} · ${device.companionApp}',
          ),
          if (device.hasGattInventory)
            layerTile(
              title: 'GATT inventory',
              subtitle:
                  '${device.gattServiceCount} services / ${device.gattCharacteristicCount} characteristics',
            ),
        ]),
      ],
    );
  }
}

String _scanSheetMessage(DeviceScanResult? result) {
  if (result == null) {
    return 'Нажмите кнопку ниже, чтобы запустить реальный поиск часов рядом с телефоном.';
  }

  if (result.message.trim().isNotEmpty) {
    return result.message;
  }

  return switch (result.status) {
    DeviceScanStatus.ok => result.hasDevices
        ? 'Сканирование завершено. Выберите устройство ниже.'
        : 'Сканирование завершено. Реальных устройств рядом не найдено.',
    DeviceScanStatus.permissionsRequired =>
      'BLE-сканирование упёрлось в системные разрешения.',
    DeviceScanStatus.bluetoothDisabled =>
      'Bluetooth выключен. Включите его и повторите сканирование.',
    DeviceScanStatus.unsupported =>
      'На этой платформе BLE-скан пока не доступен.',
    DeviceScanStatus.error => 'Сканирование завершилось ошибкой.',
  };
}

Widget _integrationStatusTag(
  String label,
  WatchIntegrationCheckStatus status,
) {
  return layerTag(
    label,
    background: _integrationStatusBackground(status),
    foreground: _integrationStatusForeground(status),
  );
}

Color _integrationStatusBackground(WatchIntegrationCheckStatus status) {
  return switch (status) {
    WatchIntegrationCheckStatus.passed => const Color(0x1446725F),
    WatchIntegrationCheckStatus.warning => const Color(0x148A6A53),
    WatchIntegrationCheckStatus.failed => const Color(0x14A55346),
    WatchIntegrationCheckStatus.pending => const Color(0x14516B7B),
  };
}

Color _integrationStatusForeground(WatchIntegrationCheckStatus status) {
  return switch (status) {
    WatchIntegrationCheckStatus.passed => AppTokens.success,
    WatchIntegrationCheckStatus.warning => AppTokens.control,
    WatchIntegrationCheckStatus.failed => AppTokens.critical,
    WatchIntegrationCheckStatus.pending => AppTokens.device,
  };
}
