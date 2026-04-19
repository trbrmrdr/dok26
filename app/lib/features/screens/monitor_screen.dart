import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/runtime_store_state.dart';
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
      'Экран мониторинга теперь показывает только активное реальное устройство и текущий runtime summary. Без устройства — честное пустое состояние.';

  @override
  String get kicker => 'live summary';

  @override
  String get step => 'Монитор';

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
    final ward = controller.selectedWard;
    final binding = controller.activeDevice;
    final hasRuntimeData = controller.hasRuntimeDataFor(binding);
    final runtimeStore = controller.runtimeStore;
    final latestLocation = controller.latestLocationRecord;
    final pulseSeries = controller.pulseSeriesForSelectedWard();

    if (binding == null) {
      return Column(
        children: <Widget>[
          appPanel(
            context: context,
            tone: AppPanelTone.soft,
            eyebrow: 'пустое состояние',
            title: 'Нет подключённого устройства',
            body:
                'Боевой мониторинг без реального устройства не запускается. Сначала добавь часы и выполни первую синхронизацию.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                appInfoStrip(
                  context: context,
                  title: 'Что делать дальше',
                  body:
                      'Открой экран устройств, добавь реальные часы, затем вернись сюда и запусти первый sync.',
                  tone: AppPanelTone.soft,
                ),
                const SizedBox(height: AppTokens.space12),
                actionButton(
                  context: context,
                  label: 'Открыть устройства',
                  onPressed: () => onNavigate(AppRoutes.devicesLab),
                ),
                const SizedBox(height: AppTokens.space10),
                actionButton(
                  context: context,
                  label: 'Открыть подключение',
                  onPressed: () => onNavigate(AppRoutes.connect),
                  tone: AppActionTone.secondary,
                ),
              ],
            ),
          ),
        ],
      );
    }

    final monitorMode = resolveDataMode(controller);
    final recordedLabel = formatRuntimeTimestampLabel(binding.lastSyncAtIso);
    final updatedLabel = runtimeStore.lastAckLabel;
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
          title: binding.watchModel,
          body: '${binding.adapterLabel} · ${binding.layerLabel}',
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
                  statusBadge(
                    label: binding.isTestDevice ? 'test' : 'real',
                    tone: binding.isTestDevice
                        ? AppBadgeTone.muted
                        : AppBadgeTone.online,
                  ),
                  _MonitorTag(
                    label: monitorMode == ScreenDataMode.real
                        ? 'боевой runtime'
                        : 'test / mixed',
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              detailRow(
                label: 'Последнее измерение',
                value: hasRuntimeData ? ward.syncAge : 'ещё не получено',
              ),
              detailRow(
                label: 'Последняя точка',
                value: hasRuntimeData ? ward.locationAge : 'ещё не получено',
              ),
              detailRow(
                label: 'Последний sync',
                value: recordedLabel,
              ),
              detailRow(
                label: 'Последний ack',
                value: updatedLabel,
              ),
              detailRow(
                label: 'Источник',
                value: binding.statusText,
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
              'Если здесь висит старое обновление, сначала оживляем companion app и часы, потом запрашиваем sync в приложении.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              appInfoStrip(
                context: context,
                title: 'Нормальная свежесть',
                body: controller.currentFreshnessTarget,
                tone: AppPanelTone.soft,
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Что сделать сейчас',
                body:
                    'Короткий путь: телефон -> companion app -> часы -> ручной refresh в мониторинге.',
                initiallyExpanded: false,
                child: appStepList(
                  items: controller.currentSyncNowSteps,
                  ordered: true,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        if (!hasRuntimeData) ...<Widget>[
          appPanel(
            context: context,
            tone: AppPanelTone.soft,
            eyebrow: 'ожидаем данные',
            title: 'Живые данные ещё не пришли',
            body:
                'Устройство уже добавлено, но первый реальный sync ещё не дал vitals и историю. До этого монитор не рисует seed-метрики.',
            child: appInfoStrip(
              context: context,
              title: 'Следующий шаг',
              body:
                  'Открой companion app часов, добейся реального подключения и потом запусти первый sync. После этого монитор начнёт показывать только живые данные.',
              tone: AppPanelTone.soft,
            ),
          ),
        ] else ...<Widget>[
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
                      value: binding.batteryPct > 0
                          ? '${binding.batteryPct}%'
                          : 'ещё не получено',
                      note: binding.isConnected
                          ? 'устройство онлайн'
                          : 'нужна проверка',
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
                      subtitle: binding.watchModel,
                      unit: 'bpm',
                      latestLabel: '${ward.lastPulse} bpm',
                      points: pulseSeries,
                      step: const Duration(minutes: 5),
                      recordedAtLabel: recordedLabel,
                      updatedAtLabel: updatedLabel,
                      cadenceLabel: controller.currentFreshnessTarget,
                      note: ward.note,
                      mode: monitorMode == ScreenDataMode.real
                          ? ChartDataMode.real
                          : ChartDataMode.mixed,
                      accent: AppTokens.accent,
                    ),
                  );
                },
                child: SizedBox(
                  height: 132,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: pulseSeries.map((value) {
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
        ],
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'карта',
          title: latestLocation?.coordinateLabel ?? ward.locationLabel,
          body: latestLocation == null
              ? 'Последняя точка: ${ward.locationAge}'
              : 'Последняя точка: ${formatRuntimeTimestampLabel(latestLocation.measuredAtIso)} · accuracy ${latestLocation.accuracyM.toStringAsFixed(0)} м',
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
                  child: _MapMarker(color: AppTokens.warning),
                ),
                const Positioned(
                  right: 54,
                  bottom: 32,
                  child: _MapMarker(color: AppTokens.signal),
                ),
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
              'Последние реальные данные в пределах ожидаемого диапазона.',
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
          onPressed:
              controller.isSyncingWard ? null : controller.refreshSelectedWard,
        ),
        const SizedBox(height: AppTokens.space10),
        actionButton(
          context: context,
          label: 'Снять GPS сейчас',
          onPressed: () {
            controller.captureCurrentLocation();
          },
          tone: AppActionTone.secondary,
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
        size.width * 0.75,
        120,
        size.width - 60,
        size.height - 36,
      );
    canvas.drawPath(path, pathPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
