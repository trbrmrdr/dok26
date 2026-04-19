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
  String get title => 'Приложение наблюдения, а не лендинг';

  @override
  String get subtitle =>
      'Flutter-shell уже собран под Android, iOS и web. React-верстка осталась reference, а мобильная логика вынесена в базовые экраны и слои.';

  @override
  String get kicker => 'mobile prototype';

  @override
  String get step => 'Старт';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final ward = controller.selectedWard;
    final binding = controller.activeDevice;
    final hasRuntimeData = controller.hasRuntimeDataFor(binding);

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'два первых сценария',
          title: 'Быстрый старт',
          body:
              'Для MVP есть две главные кнопки: подключить устройство и открыть мониторинг.',
          child: Column(
            children: <Widget>[
              actionButton(
                context: context,
                label: binding?.isConnected == true
                    ? 'Перейти к устройству'
                    : 'Подключить устройство',
                onPressed: () => onNavigate(
                  binding?.isConnected == true
                      ? AppRoutes.devicesLab
                      : AppRoutes.connect,
                ),
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Открыть устройства',
                tone: AppActionTone.secondary,
                onPressed: () => onNavigate(AppRoutes.devicesLab),
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Открыть монитор',
                tone: AppActionTone.ghost,
                onPressed: () => onNavigate(AppRoutes.monitor),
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
        else if (!hasRuntimeData)
          appInfoStrip(
            context: context,
            title: 'Устройство добавлено, но живых данных ещё нет',
            body:
                'Часы уже добавлены в runtime, но первый реальный sync ещё не завершён. До этого момента карточки vitals скрыты.',
            tone: AppPanelTone.soft,
          )
        else
          adaptiveTileGrid(
            children: <Widget>[
              metricTile(
                context: context,
                label: 'Последний pulse',
                value: '${ward.lastPulse} bpm',
                note: ward.syncAge,
              ),
              metricTile(
                context: context,
                label: 'SpO2',
                value: '${ward.spo2}%',
                note: ward.locationLabel,
              ),
            ],
          ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'архитектура',
          title: 'Три слоя подключения уже заложены',
          body:
              'L1 Health Layer, L2 Vendor SDK/BLE, L3 Internal App для research. UI всегда работает только с нашей нормализованной моделью данных.',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              statusBadge(label: 'L1 health', tone: AppBadgeTone.online),
              statusBadge(label: 'L2 vendor', tone: AppBadgeTone.warn),
              statusBadge(label: 'L3 research', tone: AppBadgeTone.muted),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'что уже работает',
          title: 'Server, cache и mock sync живые',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(controller.serverRuntime.statusLine),
              const SizedBox(height: AppTokens.space12),
              Text(
                controller.cacheStatus,
                style: const TextStyle(color: AppTokens.textSoft),
              ),
              const SizedBox(height: AppTokens.space14),
              actionButton(
                context: context,
                label: 'Открыть список людей',
                onPressed: () => onNavigate(AppRoutes.wards),
                tone: AppActionTone.ghost,
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Проверить устройства и разрешения',
                onPressed: () => onNavigate(AppRoutes.devicesLab),
                tone: AppActionTone.secondary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
