import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import 'app_routes.dart';

class HomeScreen extends BaseScreen {
  const HomeScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
  }) : super(onBack: null);

  @override
  String get title => 'Локальный runtime';

  @override
  String get subtitle =>
      'Главный экран показывает только реальный локальный runtime: часы, GPS, запись в SQLite и состояние фонового сбора.';

  @override
  String get kicker => 'runtime';

  @override
  String get step => 'Старт';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final ward = controller.selectedWard;
    final binding = controller.activeDevice;
    final hasRuntimeData = controller.hasRuntimeDataFor(binding);
    final demoEnabled = controller.isDemoModeEnabled;
    final recentEvents = controller.recentTimelineEntries.take(4).toList();

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'быстрые действия',
          title: 'Что сейчас происходит',
          body: binding == null
              ? 'Сначала добавь реальные часы. После этого здесь появятся vitals, GPS и локальные записи.'
              : '${binding.watchModel} · ${controller.activeDeviceConnectionLabel} · ${controller.collectorModeLabel}',
          child: Column(
            children: <Widget>[
              adaptiveTileGrid(
                compactColumns: 1,
                children: <Widget>[
                  metricTile(
                    context: context,
                    label: 'Следующий GPS',
                    value: controller.nextGpsCheckLabel,
                    note: controller.latestLocationQualityLabel,
                  ),
                  metricTile(
                    context: context,
                    label: 'Следующий sync',
                    value: controller.nextRuntimeSyncLabel,
                    note: controller.localQueueStatusLabel,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              adaptiveTileGrid(
                compactColumns: 1,
                children: <Widget>[
                  actionButton(
                    context: context,
                    label: binding?.isConnected == true
                        ? 'Открыть устройства'
                        : 'Подключить устройство',
                    onPressed: () => onNavigate(
                      binding?.isConnected == true
                          ? AppRoutes.devicesLab
                          : AppRoutes.connect,
                    ),
                  ),
                  actionButton(
                    context: context,
                    label: 'Открыть монитор',
                    tone: AppActionTone.secondary,
                    onPressed: () => onNavigate(AppRoutes.monitor),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        if (binding == null)
          appInfoStrip(
            context: context,
            title: 'Нет подключённого устройства',
            body:
                'До добавления реальных часов главный экран не показывает боевые device-метрики. Сначала подключи устройство.',
            tone: AppPanelTone.soft,
          )
        else if (controller.needsManualSync)
          appInfoStrip(
            context: context,
            title: controller.staleDataTitle,
            body: controller.staleDataMessage,
            tone: AppPanelTone.soft,
          )
        else if (!hasRuntimeData)
          appInfoStrip(
            context: context,
            title: 'Устройство добавлено, но живых данных ещё нет',
            body:
                'Часы уже добавлены в runtime, но первый реальный sync ещё не завершён. До этого момента карточки vitals скрыты.',
            tone: AppPanelTone.soft,
          )
        else
          Column(
            children: <Widget>[
              adaptiveTileGrid(
                children: <Widget>[
                  metricTile(
                    context: context,
                    label: 'Последний pulse',
                    value: '${ward.lastPulse} bpm',
                    note: controller.latestMeasuredLabel,
                  ),
                  metricTile(
                    context: context,
                    label: 'SpO2',
                    value: '${ward.spo2}%',
                    note: controller.latestReceivedLabel,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appPanel(
                context: context,
                tone: AppPanelTone.soft,
                eyebrow: 'устройство',
                title: binding.watchModel,
                body:
                    '${binding.adapterLabel} · ${controller.activeDeviceConnectionLabel}',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    adaptiveTileGrid(
                      compactColumns: 1,
                      children: <Widget>[
                        metricTile(
                          context: context,
                          label: 'GPS качество',
                          value: controller.latestLocationQualityLabel,
                          note: controller.latestLocationMeasuredLabel,
                        ),
                        metricTile(
                          context: context,
                          label: 'Локальная очередь',
                          value: controller.localQueueStatusLabel,
                          note: controller.platformRuntime.runtimeServiceActive
                              ? 'background активен'
                              : 'только foreground',
                        ),
                      ],
                    ),
                    const SizedBox(height: AppTokens.space12),
                    detailRow(
                      label: 'Синхронизировано',
                      value: controller.latestSyncedLabel,
                    ),
                    detailRow(
                      label: 'GPS',
                      value: controller.latestLocationMeasuredLabel,
                    ),
                    detailRow(
                      label: 'Runtime service',
                      value: controller.platformRuntime.runtimeServiceActive
                          ? 'активен'
                          : 'не активен',
                    ),
                  ],
                ),
              ),
            ],
          ),
        if (binding == null || !hasRuntimeData) ...<Widget>[
          const SizedBox(height: AppTokens.space10),
          actionButton(
            context: context,
            label: demoEnabled ? 'Скрыть demo-данные' : 'Показать demo-данные',
            onPressed:
                demoEnabled ? controller.disableDemoMode : controller.enableDemoMode,
            tone: AppActionTone.ghost,
          ),
        ],
        if (recentEvents.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppTokens.space14),
          appPanel(
            context: context,
            eyebrow: 'последние события',
            title: 'Что реально записалось',
            body: 'Это последние локальные записи из SQLite: vitals, GPS и device state.',
            child: Column(
              children: recentEvents
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space10),
                      child: appInfoStrip(
                        context: context,
                        title: item.title,
                        body:
                            '${item.subtitle}\nизмерено: ${controller.formatTimestampLabel(item.measuredAtIso)} · получено: ${controller.formatTimestampLabel(item.receivedAtIso)}${item.qualityLabel == null ? '' : '\n${item.qualityLabel}'}',
                        tone: item.kind == RuntimeTimelineKind.location
                            ? AppPanelTone.accent
                            : item.kind == RuntimeTimelineKind.device
                                ? AppPanelTone.soft
                                : AppPanelTone.normal,
                      ),
                    ),
                  )
                  .toList(growable: false),
            ),
          ),
        ],
      ],
    );
  }
}
