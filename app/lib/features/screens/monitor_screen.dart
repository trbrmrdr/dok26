import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/device_debug.dart';
import '../../core/models/ward.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/time_series_chart_sheet.dart';
import 'app_routes.dart';

class MonitorScreen extends BaseScreen {
  const MonitorScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  ScreenBranch get branch => ScreenBranch.trust;

  @override
  String get title => 'Живой мониторинг и витальные данные';

  @override
  String get subtitle =>
      'Этот экран уже собран как mobile dashboard: vitals, карта, тревоги и быстрые действия в одном потоке.';

  @override
  String get kicker => 'live summary';

  @override
  String get step => 'Монитор';

  @override
  ScreenDataMode resolveDataMode(AppController controller) {
    final selectedWatch = controller.selectedDebugWatch;
    if (controller.deviceBinding == null) {
      return ScreenDataMode.demo;
    }
    if (selectedWatch.state == DebugWatchState.verified) {
      return ScreenDataMode.mixed;
    }
    return ScreenDataMode.demo;
  }

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final ward = controller.selectedWard;
    final binding = controller.deviceBinding;
    final selectedWatch = controller.selectedDebugWatch;
    final monitorMode = resolveDataMode(controller);
    final pulseMetric = selectedWatch.metrics.firstWhere(
      (metric) => metric.id == 'pulse-day',
      orElse: () => selectedWatch.metrics.first,
    );
    WardAlert? latestAlert;
    for (final alert in ward.alerts) {
      if (alert.status == AlertState.newAlert) {
        latestAlert = alert;
        break;
      }
    }

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          eyebrow: 'источник',
          title: binding?.watchModel ?? selectedWatch.title,
          body: binding == null
              ? 'Устройство ещё не привязано. Сейчас монитор показывает локальный preview потока.'
              : '${binding.adapterLabel} · ${binding.layerLabel}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space8,
                children: <Widget>[
                  statusBadge(
                    label: ward.online ? 'онлайн' : 'offline',
                    tone: ward.online
                        ? AppBadgeTone.online
                        : AppBadgeTone.critical,
                  ),
                  _MonitorTag(
                    label: monitorMode == ScreenDataMode.demo
                        ? 'полное demo'
                        : 'demo / real',
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              detailRow(
                label: 'Последнее измерение',
                value: ward.syncAge,
              ),
              detailRow(
                label: 'Последняя точка',
                value: ward.locationAge,
              ),
              detailRow(
                label: 'Источник',
                value: binding?.statusText ?? selectedWatch.stateNote,
              ),
              if (controller.isSyncingWard) ...<Widget>[
                const SizedBox(height: AppTokens.space8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: controller.wardSyncProgress,
                    minHeight: 8,
                    backgroundColor: AppTokens.line,
                    color: AppTokens.accent,
                  ),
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
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'что делать при stale',
          title: 'Как подтянуть свежие данные',
          body:
              'Если здесь висит старое обновление, сначала оживляем companion app и часы, потом запрашиваем sync в нашем приложении.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              appInfoStrip(
                context: context,
                title: 'Нормальная свежесть',
                body: selectedWatch.freshnessTarget,
                tone: AppPanelTone.soft,
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Что сделать сейчас',
                body:
                    'Короткий путь: телефон -> companion app -> часы -> ручной refresh в мониторинге.',
                initiallyExpanded: false,
                child: appStepList(
                  items: selectedWatch.syncNowSteps,
                  ordered: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'текущее состояние',
          title: '${ward.name} · ${ward.relation}',
          child: Column(
            children: <Widget>[
              adaptiveTileGrid(
                columns: 3,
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
                    note: 'по последнему sync',
                  ),
                  metricTile(
                    context: context,
                    label: 'Battery',
                    value: '${ward.batteryPct}%',
                    note: ward.online ? 'устройство онлайн' : 'нужна проверка',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'тренд',
          title: 'Последние измерения',
          body:
              'Тапни по графику, чтобы открыть детальный просмотр по времени с zoom и pan.',
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppTokens.radiusLg),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              onTap: () {
                openTimeSeriesChartSheet(
                  context,
                  config: TimeSeriesChartConfig(
                    title: 'Pulse history',
                    subtitle: binding?.watchModel ?? selectedWatch.title,
                    unit: 'bpm',
                    latestLabel: '${ward.lastPulse} bpm',
                    points: ward.pulseHistory,
                    step: const Duration(minutes: 5),
                    recordedAtLabel: pulseMetric.recordedAtLabel,
                    updatedAtLabel: pulseMetric.updatedAtLabel,
                    cadenceLabel: pulseMetric.cadenceLabel,
                    note: ward.note,
                    mode: monitorMode == ScreenDataMode.demo
                        ? ChartDataMode.demo
                        : ChartDataMode.mixed,
                    accent: AppTokens.accent,
                  ),
                );
              },
              child: SizedBox(
                height: 132,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: ward.pulseHistory.map((value) {
                    return Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: <Widget>[
                          Container(
                            width: 18,
                            height: 32 + (value - 70) * 3,
                            decoration: BoxDecoration(
                              color: AppTokens.accent.withOpacity(0.78),
                              borderRadius: BorderRadius.circular(999),
                            ),
                          ),
                          const SizedBox(height: AppTokens.space8),
                          Text(
                            '$value',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTokens.textSoft,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'карта',
          title: ward.locationLabel,
          body: 'Последняя точка: ${ward.locationAge}',
          child: Container(
            height: 140,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTokens.radiusLg),
              gradient: const LinearGradient(
                colors: <Color>[Color(0xFFF5F1EA), Color(0xFFE9E2D8)],
              ),
            ),
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: CustomPaint(painter: _MapLinesPainter()),
                ),
                const Positioned(
                    left: 36,
                    top: 42,
                    child: _MapMarker(color: AppTokens.warning)),
                const Positioned(
                    right: 54,
                    bottom: 32,
                    child: _MapMarker(color: AppTokens.signal)),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: latestAlert != null ? AppPanelTone.danger : AppPanelTone.normal,
          eyebrow: 'тревоги',
          title: latestAlert?.title ?? 'Критических тревог нет',
          body: latestAlert?.message ??
              'Последние данные в пределах ожидаемого диапазона.',
          child: Row(
            children: <Widget>[
              statusBadge(
                label:
                    latestAlert != null ? latestAlert.severity.name : 'stable',
                tone: latestAlert != null
                    ? latestAlert.severity == AlertSeverity.critical
                        ? AppBadgeTone.critical
                        : AppBadgeTone.warn
                    : AppBadgeTone.online,
              ),
              const SizedBox(width: AppTokens.space12),
              Expanded(
                child: Text(
                  latestAlert?.triggeredAt ?? 'спокойно',
                  textAlign: TextAlign.right,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: controller.isSyncingWard
              ? 'Обновляем: ${(controller.wardSyncProgress * 100).round()}%'
              : 'Запросить sync сейчас',
          onPressed: controller.isSyncingWard
              ? null
              : () => controller.refreshSelectedWard(),
        ),
        const SizedBox(height: AppTokens.space10),
        actionButton(
          context: context,
          label: 'Подтвердить alert',
          onPressed: latestAlert == null ? null : controller.acknowledgeAlert,
          tone: AppActionTone.secondary,
        ),
        const SizedBox(height: AppTokens.space10),
        actionButton(
          context: context,
          label: 'Открыть медкарту',
          onPressed: () => onNavigate(AppRoutes.medicalCard),
          tone: AppActionTone.ghost,
        ),
      ],
    );
  }
}

class _MonitorTag extends StatelessWidget {
  const _MonitorTag({required this.label});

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
        ),
      ),
    );
  }
}

class _MapMarker extends StatelessWidget {
  const _MapMarker({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: <BoxShadow>[
          BoxShadow(color: color.withOpacity(0.24), blurRadius: 12),
        ],
      ),
    );
  }
}

class _MapLinesPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final linePaint = Paint()
      ..color = AppTokens.textSoft.withOpacity(0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (var i = 0; i < 4; i += 1) {
      final y = 24.0 + (i * 28);
      canvas.drawLine(Offset(16, y), Offset(size.width - 16, y), linePaint);
    }

    final pathPaint = Paint()
      ..color = AppTokens.accent.withOpacity(0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    final path = Path()
      ..moveTo(46, 50)
      ..quadraticBezierTo(size.width * 0.42, 24, size.width * 0.58, 78)
      ..quadraticBezierTo(
          size.width * 0.75, 120, size.width - 60, size.height - 36);
    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
