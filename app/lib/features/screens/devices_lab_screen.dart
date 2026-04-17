import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/device_debug.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/permission_gate_panel.dart';
import '../widgets/time_series_chart_sheet.dart';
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
      'Экран подключения часов, обязательных доступов и графиков, которые приложение рисует само после синхронизации.';

  @override
  String get kicker => 'устройства';

  @override
  String get step => 'Устройства';

  @override
  ScreenDataMode resolveDataMode(AppController controller) {
    final watch = controller.selectedDebugWatch;
    final hasReal =
        watch.metrics.any((metric) => metric.origin == DebugDataOrigin.real);
    final hasDemo =
        watch.metrics.any((metric) => metric.origin == DebugDataOrigin.demo);
    if (hasReal && hasDemo) {
      return ScreenDataMode.mixed;
    }
    if (hasReal) {
      return ScreenDataMode.real;
    }
    return ScreenDataMode.demo;
  }

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final platformLabel = controller.activeDebugPlatformLabel;
    final selectedWatch = controller.selectedDebugWatch;
    final permissions = controller.permissionsForWatch(selectedWatch);
    final hostDevices = controller.activeHostDevices;
    final watches = controller.activeDebugWatches;
    final needsSyncHelp = selectedWatch.metrics
        .any((metric) => metric.state == DebugMetricState.expected);
    final recommendedAdapter = controller.adapters.firstWhere(
      (item) => item.id == selectedWatch.recommendedAdapterId,
      orElse: () => controller.adapters.first,
    );

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'текущий девайс',
          title: 'Что уже видно на $platformLabel',
          body:
              'Показываем только текущую платформу: хост-девайс, доступные часы и статус синхронизации.',
          child: AppDisclosurePanel(
            title: 'Хост-устройства',
            body:
                'Это служебная сводка окружения. Разворачивай только когда нужно сверить runtime.',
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
                          (host) => _HostCard(host: host),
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
              'L1 и L2 считаем боевыми путями. L3 оставляем как служебный исследовательский слой.',
          child: AppDisclosurePanel(
            title: 'L1 / L2 / L3',
            body:
                'Эта часть редко меняется. Основной рабочий контент ниже: часы, доступы и графики.',
            initiallyExpanded: false,
            child: Column(
              children: controller.adapters.map((adapter) {
                final isRecommended =
                    adapter.id == selectedWatch.recommendedAdapterId;
                return Container(
                  margin: const EdgeInsets.only(bottom: AppTokens.space12),
                  padding: const EdgeInsets.all(AppTokens.space14),
                  decoration: BoxDecoration(
                    color: isRecommended
                        ? const Color(0x1F3C6660)
                        : Colors.white.withOpacity(0.72),
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    border: Border.all(
                      color: isRecommended ? AppTokens.accent : AppTokens.line,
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
                                  label: isRecommended ? 'target' : 'fallback',
                                  tone: isRecommended
                                      ? AppBadgeTone.online
                                      : adapter.debugOnly
                                          ? AppBadgeTone.muted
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
          eyebrow: 'часы',
          title: 'Какие часы доступны на $platformLabel',
          body:
              'Тап по карточке меняет активный сценарий для текущей платформы и подготавливает подключение.',
          child: AppDisclosurePanel(
            title: 'Подключённые и доступные устройства',
            body:
                'Список часов можно свернуть, чтобы экран оставался компактным.',
            initiallyExpanded: true,
            child: Column(
              children: watches.map((watch) {
                final selected = watch.id == selectedWatch.id;
                return _WatchCard(
                  watch: watch,
                  selected: selected,
                  onTap: () => controller.selectDebugWatch(watch.id),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: selectedWatch.state == DebugWatchState.verified
              ? AppPanelTone.accent
              : AppPanelTone.soft,
          eyebrow: 'активное устройство',
          title: selectedWatch.title,
          body:
              '${selectedWatch.hostDeviceLabel} · ${selectedWatch.companionApp}',
          child: AppDisclosurePanel(
            title: 'Статус, возможности и маршрут данных',
            body:
                'Основная карточка устройства. Её можно свернуть, когда нужен только список часов или графики.',
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: <Widget>[
                    _MetaChip(
                      label: selectedWatch.state == DebugWatchState.verified
                          ? 'локальные данные'
                          : 'preview',
                    ),
                    _MetaChip(label: platformLabel),
                  ],
                ),
                const SizedBox(height: AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: <Widget>[
                    statusBadge(
                      label: selectedWatch.stateLabel,
                      tone: selectedWatch.state == DebugWatchState.verified
                          ? AppBadgeTone.online
                          : selectedWatch.state == DebugWatchState.documented
                              ? AppBadgeTone.warn
                              : AppBadgeTone.muted,
                    ),
                    statusBadge(
                      label: recommendedAdapter.label,
                      tone: AppBadgeTone.muted,
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space14),
                detailRow(label: 'Статус', value: selectedWatch.stateNote),
                detailRow(
                    label: 'BLE / имя', value: selectedWatch.bluetoothName),
                detailRow(label: 'Firmware', value: selectedWatch.firmware),
                detailRow(
                  label: 'Маршрут данных',
                  value: selectedWatch.dataRoute,
                ),
                detailRow(
                  label: 'Целевая частота',
                  value: selectedWatch.syncCadence,
                ),
                appInfoStrip(
                  context: context,
                  title: 'Нормальная свежесть данных',
                  body: selectedWatch.freshnessTarget,
                  tone: selectedWatch.state == DebugWatchState.verified
                      ? AppPanelTone.accent
                      : AppPanelTone.soft,
                ),
                const SizedBox(height: AppTokens.space8),
                const Text(
                  'Что можно сделать с этими часами',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.textSoft,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: selectedWatch.availableActions
                      .map(
                        (item) => statusBadge(
                          label: item,
                          tone: AppBadgeTone.warn,
                        ),
                      )
                      .toList(),
                ),
                const SizedBox(height: AppTokens.space14),
                const Text(
                  'Что можно читать',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppTokens.textSoft,
                  ),
                ),
                const SizedBox(height: AppTokens.space8),
                Wrap(
                  spacing: AppTokens.space8,
                  runSpacing: AppTokens.space8,
                  children: selectedWatch.supportedDataTypes
                      .map(
                        (item) => statusBadge(
                          label: item,
                          tone: AppBadgeTone.muted,
                        ),
                      )
                      .toList(),
                ),
                if (needsSyncHelp) ...<Widget>[
                  const SizedBox(height: AppTokens.space14),
                  actionButton(
                    context: context,
                    label: 'Как включить синхронизацию',
                    tone: AppActionTone.secondary,
                    onPressed: () {
                      controller.applyDebugWatch(selectedWatch.id);
                      onNavigate(AppRoutes.connect);
                    },
                  ),
                ],
                const SizedBox(height: AppTokens.space14),
                AppDisclosurePanel(
                  title: 'Как получить свежие данные сейчас',
                  body:
                      'Короткий план действий: что открыть на телефоне, в companion app и на самих часах.',
                  initiallyExpanded: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      appStepList(
                        items: selectedWatch.syncNowSteps,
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
                                : () => controller.refreshSelectedWard(),
                          ),
                          actionButton(
                            context: context,
                            label: 'Открыть подключение и права',
                            tone: AppActionTone.secondary,
                            onPressed: () {
                              controller.applyDebugWatch(selectedWatch.id);
                              onNavigate(AppRoutes.connect);
                            },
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
                      'Показываем признаки успешного обновления, чтобы не ориентироваться только на общий статус.',
                  initiallyExpanded: false,
                  child: appStepList(items: selectedWatch.freshnessChecks),
                ),
                const SizedBox(height: AppTokens.space12),
                AppDisclosurePanel(
                  title: 'Как подключать',
                  body:
                      'Пошаговая инструкция разворачивается только по запросу, чтобы не мешать графикам.',
                  initiallyExpanded: false,
                  child: appStepList(
                    items: selectedWatch.stepsToConnect,
                    ordered: true,
                  ),
                ),
                const SizedBox(height: AppTokens.space12),
                AppDisclosurePanel(
                  title: 'Если данные старые или не приходят',
                  body:
                      'Это блок для stale-сценариев: когда на экране висит старый snapshot или companion app молчит.',
                  initiallyExpanded: false,
                  child: appStepList(items: selectedWatch.troubleshooting),
                ),
                const SizedBox(height: AppTokens.space12),
                AppDisclosurePanel(
                  title: 'Ограничения и caveats',
                  body:
                      'Эти пункты оставляем в свернутом виде, чтобы основной интерфейс был про часы и графики.',
                  initiallyExpanded: false,
                  child: appStepList(items: selectedWatch.limitations),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'графики',
          title: 'Какие данные уже можно рисовать',
          body:
              'Графики строим внутри приложения. Если данных ещё нет, оставляем подсказку, как включить синхронизацию.',
          child: AppDisclosurePanel(
            title: 'Графики и история слива',
            body:
                'Здесь видно, когда данные записались, когда были подтянуты и как часто они приходят.',
            initiallyExpanded: true,
            child: Column(
              children: selectedWatch.metrics
                  .map(
                    (metric) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space12),
                      child: _MetricCard(
                        metric: metric,
                        subtitle: selectedWatch.title,
                        onSyncHelp: metric.state == DebugMetricState.expected
                            ? () {
                                controller.applyDebugWatch(selectedWatch.id);
                                onNavigate(AppRoutes.connect);
                              }
                            : null,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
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
              label: 'Открыть подключение и права',
              onPressed: () {
                controller.applyDebugWatch(selectedWatch.id);
                onNavigate(AppRoutes.connect);
              },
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
    );
  }
}

class _HostCard extends StatelessWidget {
  const _HostCard({required this.host});

  final DebugHostDevice host;

  @override
  Widget build(BuildContext context) {
    return metricTile(
      context: context,
      label: '${host.name} · ${host.osVersion}',
      value: host.status,
      note: '${host.identifier}\n${host.note}',
    );
  }
}

class _WatchCard extends StatelessWidget {
  const _WatchCard({
    required this.watch,
    required this.selected,
    required this.onTap,
  });

  final DebugWatchDevice watch;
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
                            watch.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: AppTokens.space8),
                          Text(
                            watch.hostDeviceLabel,
                            style: const TextStyle(
                              color: AppTokens.textSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppTokens.space12),
                    statusBadge(
                      label: watch.stateLabel,
                      tone: watch.state == DebugWatchState.verified
                          ? AppBadgeTone.online
                          : watch.state == DebugWatchState.documented
                              ? AppBadgeTone.warn
                              : AppBadgeTone.muted,
                    ),
                  ],
                ),
                const SizedBox(height: AppTokens.space10),
                Text(
                  watch.stateNote,
                  style: const TextStyle(
                    color: AppTokens.textSoft,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.metric,
    required this.subtitle,
    this.onSyncHelp,
  });

  final DebugMetricSeries metric;
  final String subtitle;
  final VoidCallback? onSyncHelp;

  @override
  Widget build(BuildContext context) {
    final tone = switch (metric.state) {
      DebugMetricState.live => AppBadgeTone.online,
      DebugMetricState.cached => AppBadgeTone.warn,
      DebugMetricState.expected => AppBadgeTone.muted,
    };
    final stateLabel = switch (metric.state) {
      DebugMetricState.live => 'синхронизировано',
      DebugMetricState.cached => 'снимок',
      DebugMetricState.expected => 'ожидаем',
    };
    final sourceLabel = switch (metric.origin) {
      DebugDataOrigin.real => 'real',
      DebugDataOrigin.demo => 'demo',
      DebugDataOrigin.mixed => 'demo / real',
    };
    final chartMode = switch (metric.origin) {
      DebugDataOrigin.real => ChartDataMode.real,
      DebugDataOrigin.demo => ChartDataMode.demo,
      DebugDataOrigin.mixed => ChartDataMode.mixed,
    };
    final accent = tone == AppBadgeTone.online
        ? AppTokens.accent
        : tone == AppBadgeTone.warn
            ? AppTokens.warning
            : AppTokens.textSoft;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppTokens.radiusLg),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        onTap: () {
          openTimeSeriesChartSheet(
            context,
            config: TimeSeriesChartConfig(
              title: metric.label,
              subtitle: subtitle,
              unit: metric.unit,
              latestLabel: metric.latestLabel,
              points: metric.history,
              step: Duration(seconds: metric.stepSeconds),
              recordedAtLabel: metric.recordedAtLabel,
              updatedAtLabel: metric.updatedAtLabel,
              cadenceLabel: metric.cadenceLabel,
              note: metric.note,
              mode: chartMode,
              accent: accent,
            ),
          );
        },
        child: Container(
          padding: const EdgeInsets.all(AppTokens.space16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.74),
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
                      metric.label,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: AppTokens.space12),
                  statusBadge(label: stateLabel, tone: tone),
                  const SizedBox(width: AppTokens.space8),
                  _MetaChip(label: sourceLabel),
                ],
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                metric.latestLabel,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Тап для детального графика',
                style: TextStyle(
                  color: AppTokens.textSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              SizedBox(
                height: 92,
                child: _MetricSparkline(
                  points: metric.history,
                  accent: accent,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              Text(
                metric.note,
                style: const TextStyle(
                  color: AppTokens.textSoft,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              detailRow(
                label: 'Записано',
                value: metric.recordedAtLabel,
              ),
              detailRow(
                label: 'Обновлено',
                value: metric.updatedAtLabel,
              ),
              detailRow(
                label: 'Периодичность',
                value: metric.cadenceLabel,
              ),
              if (onSyncHelp != null) ...<Widget>[
                const SizedBox(height: AppTokens.space12),
                actionButton(
                  context: context,
                  label: 'Как получить данные',
                  tone: AppActionTone.ghost,
                  onPressed: onSyncHelp,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0x12172229),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: AppTokens.line),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: AppTokens.textSoft,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _MetricSparkline extends StatelessWidget {
  const _MetricSparkline({
    required this.points,
    required this.accent,
  });

  final List<int> points;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return const SizedBox.shrink();
    }

    return CustomPaint(
      painter: _MetricSparklinePainter(
        points: points,
        accent: accent,
      ),
      child: const SizedBox.expand(),
    );
  }
}

class _MetricSparklinePainter extends CustomPainter {
  const _MetricSparklinePainter({
    required this.points,
    required this.accent,
  });

  final List<int> points;
  final Color accent;

  @override
  void paint(Canvas canvas, Size size) {
    final framePaint = Paint()
      ..color = AppTokens.lineStrong
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final pathPaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 3;
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          accent.withOpacity(0.18),
          accent.withOpacity(0.02),
        ],
      ).createShader(Offset.zero & size);

    final minValue = points.reduce((a, b) => a < b ? a : b).toDouble();
    final maxValue = points.reduce((a, b) => a > b ? a : b).toDouble();
    final range = (maxValue - minValue).abs() < 1 ? 1.0 : maxValue - minValue;
    final stepX =
        points.length == 1 ? size.width : size.width / (points.length - 1);

    final path = Path();
    final fill = Path();

    for (var index = 0; index < points.length; index += 1) {
      final value = points[index].toDouble();
      final normalized = (value - minValue) / range;
      final dx = index * stepX;
      final dy = size.height - (normalized * (size.height - 12)) - 6;

      if (index == 0) {
        path.moveTo(dx, dy);
        fill.moveTo(dx, size.height);
        fill.lineTo(dx, dy);
      } else {
        path.lineTo(dx, dy);
        fill.lineTo(dx, dy);
      }
    }

    fill.lineTo(size.width, size.height);
    fill.close();

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Offset.zero & size,
        const Radius.circular(AppTokens.radiusMd),
      ),
      framePaint,
    );
    canvas.drawPath(fill, fillPaint);
    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant _MetricSparklinePainter oldDelegate) {
    return oldDelegate.points != points || oldDelegate.accent != accent;
  }
}
