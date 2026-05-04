import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/forms.dart';
import '../../core/models/local_records.dart';
import '../../core/models/watch_diagnostics.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/layer_ui.dart';

const List<String> _visibleHealthSourceIds = <String>[
  'health_layer',
  'xiaomi_wearable_sdk',
  'haylou_fitcloud_sdk',
  'zepp_app_sdk',
];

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
      'Health Connect и SDK-источники данных. Поиск и подключение устройств убраны из основного сценария.';

  @override
  String get kicker => 'health sources';

  @override
  String get step => 'Часы';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final devices = controller.realConnectedDevices;
    final active = controller.activeDevice?.isTestDevice == true
        ? null
        : controller.activeDevice;
    final integrationSummary = controller.watchIntegrationSummary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _sourceOverviewSection(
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
                    : 'Проверить источники',
                onPressed: controller.isSyncingWard
                    ? null
                    : controller.runWatchIntegrationCheck,
                expand: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        _activeIntegrationSection(
          context: context,
          controller: controller,
          active: active,
        ),
        const SizedBox(height: AppTokens.space16),
        layerMiniChart(
          context: context,
          title: 'Pulse history',
          values: controller.pulseSeriesForSelectedWard(),
          emptyLabel:
              'Реальные vitals от Health Connect или SDK ещё не появились.',
        ),
        const SizedBox(height: AppTokens.space16),
        _savedIntegrationsSection(
          context: context,
          controller: controller,
          devices: devices,
          active: active,
        ),
      ],
    );
  }

  Widget _sourceOverviewSection({
    required BuildContext context,
    required AppController controller,
    required DeviceBinding? active,
  }) {
    final adapters = controller.adapters
        .where((adapter) => _visibleHealthSourceIds.contains(adapter.id))
        .toList(growable: false);

    return layerSection(
      context: context,
      title: 'Источники данных',
      subtitle:
          'Видны только рабочие системные и SDK-контуры: Health Connect, Xiaomi, Haylou/FitCloud и Zepp.',
      initiallyExpanded: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          layerGroup(
            adapters
                .map(
                  (adapter) => _sourceTile(
                    controller: controller,
                    active: active,
                    sourceId: adapter.id,
                    title: adapter.label,
                    description: _sourceDescription(adapter.id),
                  ),
                )
                .toList(growable: false),
          ),
          const SizedBox(height: AppTokens.space12),
          Wrap(
            spacing: AppTokens.space10,
            runSpacing: AppTokens.space10,
            children: <Widget>[
              layerActionButton(
                label: controller.isSyncingWard
                    ? 'Sync ${(controller.wardSyncProgress * 100).round()}%'
                    : _syncActionLabel(active),
                onPressed: controller.isSyncingWard
                    ? null
                    : controller.refreshSelectedWard,
                expand: false,
              ),
              if (controller.canRequestHealthConnectPermissions)
                layerActionButton(
                  label: 'Дать доступ Health Connect',
                  onPressed: () => controller.handlePermissionAction(
                    'android.health_connect',
                  ),
                  tone: LayerButtonTone.subtle,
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
                  tone: LayerButtonTone.outline,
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
            Text(
              controller.wardSyncStatus,
              style: const TextStyle(
                color: AppTokens.textSoft,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _sourceTile({
    required AppController controller,
    required DeviceBinding? active,
    required String sourceId,
    required String title,
    required String description,
  }) {
    final vital = _latestVitalForSource(controller, sourceId);
    final metric = _latestMetricForSource(controller, sourceId);
    final activeSource = active?.adapterId == sourceId ||
        (active == null &&
            sourceId == 'health_layer' &&
            controller.hasHealthConnectAvailable);
    final selectedSource = controller.selectedAdapterId == sourceId;
    final statusLabel = _sourceStatusLabel(
      controller: controller,
      sourceId: sourceId,
      hasData: vital != null || metric != null,
      activeSource: activeSource,
    );
    final lines = <String>[
      description,
      if (sourceId == 'health_layer') controller.healthConnectStatusMessage,
      if (sourceId == 'health_layer') controller.healthConnectPermissionMessage,
      _sourceDataLine(vital, metric),
      _sourceOriginLine(vital, metric),
      _sourceTimestampLine(controller, vital, metric),
      if (sourceId == 'xiaomi_wearable_sdk' && vital == null && metric == null)
        'Xiaomi watch/app SDK bridge пока не подключён. Рабочий путь сейчас: Redmi Watch -> Mi Fitness -> Health Connect.',
    ].where((line) => line.trim().isNotEmpty).join('\n');

    return layerTile(
      title: title,
      subtitle: lines,
      trailingWidget: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Wrap(
            spacing: AppTokens.space8,
            runSpacing: AppTokens.space8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              _sourceStatusTag(statusLabel, vital != null || metric != null),
              if (activeSource)
                layerTag(
                  'active',
                  background: const Color(0x1446725F),
                  foreground: AppTokens.success,
                )
              else if (selectedSource)
                layerTag('selected'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activeIntegrationSection({
    required BuildContext context,
    required AppController controller,
    required DeviceBinding? active,
  }) {
    return layerSection(
      context: context,
      title: active == null ? 'Активный источник' : 'Активная SDK-интеграция',
      subtitle: active == null
          ? 'Без выбранной SDK-интеграции. Системный Health Connect может работать отдельно.'
          : '${active.watchModel} · ${active.adapterLabel} · ${active.layerLabel}',
      child: active == null
          ? const Text(
              'Для Xiaomi/Redmi pairing остаётся в Mi Fitness. Для Haylou и Zepp используем их SDK-интеграции, когда они уже сохранены в приложении.',
              style: TextStyle(color: AppTokens.textSoft, height: 1.45),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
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
                    title: 'Источник',
                    subtitle: '${active.adapterLabel}\n${active.layerLabel}',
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
                      label: controller.isSyncingWard
                          ? 'Sync ${(controller.wardSyncProgress * 100).round()}%'
                          : _syncActionLabel(active),
                      onPressed: controller.isSyncingWard
                          ? null
                          : controller.refreshSelectedWard,
                      expand: false,
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _savedIntegrationsSection({
    required BuildContext context,
    required AppController controller,
    required List<DeviceBinding> devices,
    required DeviceBinding? active,
  }) {
    return layerSection(
      context: context,
      title: 'Сохранённые интеграции',
      subtitle:
          'Список уже известных Health/SDK-интеграций. Поиск устройств рядом здесь не используется.',
      isEmpty: devices.isEmpty,
      emptySubtitle: 'Сохранённых интеграций пока нет.',
      child: devices.isEmpty
          ? const Text(
              'Для Xiaomi достаточно Mi Fitness + Health Connect. Haylou и Zepp появятся здесь, если их SDK-интеграции уже сохранены.',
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
            title: 'Companion app',
            subtitle:
                device.companionApp.isEmpty ? 'не задан' : device.companionApp,
          ),
        ]),
      ],
    );
  }
}

String _sourceDescription(String sourceId) {
  return switch (sourceId) {
    'health_layer' =>
      'Системный Android health layer. Для Xiaomi/Redmi сейчас подтверждённый путь: Mi Fitness пишет, Watch Guard читает реальные записи.',
    'xiaomi_wearable_sdk' =>
      'Официальный Xiaomi watch/app SDK путь, когда он станет доступен. Без внешнего аккаунтного API, root и приватной базы Mi Fitness.',
    'haylou_fitcloud_sdk' =>
      'Haylou/FitCloud SDK путь для Haylou/FitCloud часов. Его работу сохраняем отдельно от Xiaomi.',
    'zepp_app_sdk' =>
      'Zepp App SDK путь для Amazfit/Zepp часов. Его работу сохраняем отдельно от Xiaomi.',
    _ => '',
  };
}

String _syncActionLabel(DeviceBinding? active) {
  if (active == null || active.adapterId == 'health_layer') {
    return 'Sync Health Connect';
  }
  return switch (active.adapterId) {
    'xiaomi_wearable_sdk' => 'Sync Xiaomi SDK',
    'haylou_fitcloud_sdk' => 'Sync Haylou SDK',
    'zepp_app_sdk' => 'Sync Zepp SDK',
    _ => 'Sync source',
  };
}

DeviceVitalRecord? _latestVitalForSource(
  AppController controller,
  String sourceId,
) {
  for (final record in controller.recentVitalRecords) {
    if (_matchesSourceAdapter(record.sourceAdapterId, sourceId)) {
      return record;
    }
  }
  return null;
}

DeviceMetricRecord? _latestMetricForSource(
  AppController controller,
  String sourceId,
) {
  for (final record in controller.recentMetricRecords) {
    if (_matchesSourceAdapter(record.sourceAdapterId, sourceId)) {
      return record;
    }
  }
  return null;
}

bool _matchesSourceAdapter(String sourceAdapterId, String sourceId) {
  final source = sourceAdapterId.trim();
  if (source == sourceId || source.startsWith('${sourceId}_')) {
    return true;
  }
  return switch (sourceId) {
    'health_layer' =>
      source == 'android_health_layer' || source == 'android_health_background',
    'xiaomi_wearable_sdk' => source == 'xiaomi_wearable_sdk',
    'haylou_fitcloud_sdk' => source == 'haylou_fitcloud_sdk',
    'zepp_app_sdk' => source == 'zepp_app_sdk',
    _ => false,
  };
}

String _sourceStatusLabel({
  required AppController controller,
  required String sourceId,
  required bool hasData,
  required bool activeSource,
}) {
  if (sourceId == 'health_layer') {
    return controller.healthConnectStatusLabel;
  }
  if (sourceId == 'xiaomi_wearable_sdk' && !hasData) {
    return 'SDK not configured';
  }
  if (activeSource) {
    return hasData ? 'active data' : 'active';
  }
  return hasData ? 'data' : 'waiting';
}

Widget _sourceStatusTag(
  String label,
  bool hasData,
) {
  final unavailable = label.contains('not') ||
      label.contains('no access') ||
      label.contains('unavailable') ||
      label.contains('update');
  final foreground = hasData
      ? AppTokens.success
      : unavailable
          ? AppTokens.critical
          : AppTokens.control;
  final background = hasData
      ? const Color(0x1446725F)
      : unavailable
          ? const Color(0x14A55346)
          : const Color(0x148A6A53);
  return layerTag(label, background: background, foreground: foreground);
}

String _sourceDataLine(DeviceVitalRecord? vital, DeviceMetricRecord? metric) {
  final parts = <String>[
    if (vital != null && vital.pulse > 0)
      'HR ${vital.pulse} bpm${_recordSourceSuffix(
        vital.sourceLabel,
        vital.sourcePackageName,
      )}',
    if (vital != null && vital.spo2 > 0)
      'SpO2 ${vital.spo2}%${_recordSourceSuffix(
        vital.sourceLabel,
        vital.sourcePackageName,
      )}',
    if (vital != null && vital.batteryPct > 0) 'Battery ${vital.batteryPct}%',
    if (metric != null)
      '${metric.metricKey} ${metric.valueInt ?? metric.valueDouble ?? '?'}'
          '${_recordSourceSuffix(metric.sourceLabel, metric.sourcePackageName)}',
  ];
  return parts.isEmpty
      ? 'Данные: реальных записей пока нет.'
      : 'Данные: ${parts.join(' · ')}';
}

String _recordSourceSuffix(String label, String packageName) {
  final source = label.trim().isNotEmpty ? label.trim() : packageName.trim();
  return source.isEmpty ? '' : ' ($source)';
}

String _sourceOriginLine(DeviceVitalRecord? vital, DeviceMetricRecord? metric) {
  final sourceLabel = vital?.sourceLabel.trim().isNotEmpty == true
      ? vital!.sourceLabel.trim()
      : metric?.sourceLabel.trim().isNotEmpty == true
          ? metric!.sourceLabel.trim()
          : '';
  final packageName = vital?.sourcePackageName.trim().isNotEmpty == true
      ? vital!.sourcePackageName.trim()
      : metric?.sourcePackageName.trim().isNotEmpty == true
          ? metric!.sourcePackageName.trim()
          : '';
  final sourceAdapterId = vital?.sourceAdapterId.trim().isNotEmpty == true
      ? vital!.sourceAdapterId.trim()
      : metric?.sourceAdapterId.trim().isNotEmpty == true
          ? metric!.sourceAdapterId.trim()
          : '';
  final parts = <String>[
    if (sourceAdapterId.isNotEmpty) 'adapter $sourceAdapterId',
    if (sourceLabel.isNotEmpty) 'source $sourceLabel',
    if (packageName.isNotEmpty) 'package $packageName',
  ];
  return parts.isEmpty ? '' : parts.join(' · ');
}

String _sourceTimestampLine(
  AppController controller,
  DeviceVitalRecord? vital,
  DeviceMetricRecord? metric,
) {
  final latest = WatchDiagnostics.latestIso(<String>[
    vital?.measuredAtIso ?? '',
    metric?.measuredAtIso ?? '',
  ]);
  if (latest.isEmpty) {
    return '';
  }
  return 'Последняя запись: ${controller.formatTimestampLabel(latest)}';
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
