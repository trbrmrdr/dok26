import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import 'app_ui.dart';

enum ChartDataMode { demo, mixed, real }

class TimeSeriesChartConfig {
  const TimeSeriesChartConfig({
    required this.title,
    required this.unit,
    required this.latestLabel,
    required this.points,
    required this.step,
    required this.recordedAtLabel,
    required this.updatedAtLabel,
    required this.cadenceLabel,
    required this.note,
    required this.mode,
    this.subtitle,
    this.accent = AppTokens.accent,
  });

  final String title;
  final String unit;
  final String latestLabel;
  final List<int> points;
  final Duration step;
  final String recordedAtLabel;
  final String updatedAtLabel;
  final String cadenceLabel;
  final String note;
  final ChartDataMode mode;
  final String? subtitle;
  final Color accent;
}

Future<void> openTimeSeriesChartSheet(
  BuildContext context, {
  required TimeSeriesChartConfig config,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _TimeSeriesChartSheet(config: config),
  );
}

class _TimeSeriesChartSheet extends StatefulWidget {
  const _TimeSeriesChartSheet({required this.config});

  final TimeSeriesChartConfig config;

  @override
  State<_TimeSeriesChartSheet> createState() => _TimeSeriesChartSheetState();
}

class _TimeSeriesChartSheetState extends State<_TimeSeriesChartSheet> {
  late final TransformationController _transformController;

  @override
  void initState() {
    super.initState();
    _transformController = TransformationController();
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final points = _buildPoints(config.points, config.step);
    final hasPoints = points.isNotEmpty;

    return FractionallySizedBox(
      heightFactor: 0.92,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFF7F3EE),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Column(
          children: <Widget>[
            Container(
              width: 44,
              height: 5,
              margin: const EdgeInsets.only(top: 10, bottom: 14),
              decoration: BoxDecoration(
                color: AppTokens.lineStrong,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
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
                                config.title,
                                style: Theme.of(context).textTheme.displaySmall,
                              ),
                              if (config.subtitle != null) ...<Widget>[
                                const SizedBox(height: AppTokens.space8),
                                Text(
                                  config.subtitle!,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(color: AppTokens.textSoft),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: AppTokens.space12),
                        _ModeChip(mode: config.mode),
                      ],
                    ),
                    const SizedBox(height: AppTokens.space16),
                    appPanel(
                      context: context,
                      eyebrow: 'последний sample',
                      title: hasPoints ? config.latestLabel : 'Данных пока нет',
                      body:
                          hasPoints
                              ? '${config.unit} · ${config.recordedAtLabel}\nPinch to zoom, drag to move по шкале времени.'
                              : 'Локальная история для этого графика ещё не накопилась. Когда появятся записи, здесь откроется timeline.',
                      child: Row(
                        children: <Widget>[
                          actionButton(
                            context: context,
                            label: 'Сбросить масштаб',
                            tone: AppActionTone.ghost,
                            expand: false,
                            onPressed: () {
                              _transformController.value = Matrix4.identity();
                            },
                          ),
                          const Spacer(),
                          Text(
                            '${points.length} точек',
                            style: const TextStyle(
                              color: AppTokens.textSoft,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space14),
                    appPanel(
                      context: context,
                      tone: AppPanelTone.soft,
                      eyebrow: 'тайминг',
                      title: 'Когда и как пришли данные',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          detailRow(
                            label: 'Записано',
                            value: config.recordedAtLabel,
                          ),
                          detailRow(
                            label: 'Обновлено',
                            value: config.updatedAtLabel,
                          ),
                          detailRow(
                            label: 'Периодичность',
                            value: config.cadenceLabel,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppTokens.space14),
                    appPanel(
                      context: context,
                      eyebrow: 'timeline',
                      title: 'График по времени',
                      body:
                          'Смотри историю измерений, приближай и двигай график. Подписи шкалы строятся по шагу снимка.',
                      child: hasPoints
                          ? LayoutBuilder(
                              builder: (context, constraints) {
                                final chartWidth = math.max(
                                  constraints.maxWidth,
                                  points.length * 72.0,
                                );
                                return SizedBox(
                                  height: 340,
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(
                                      AppTokens.radiusLg,
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: Colors.white.withOpacity(0.7),
                                        borderRadius: BorderRadius.circular(
                                          AppTokens.radiusLg,
                                        ),
                                      ),
                                      child: InteractiveViewer(
                                        transformationController:
                                            _transformController,
                                        constrained: false,
                                        boundaryMargin: const EdgeInsets.all(48),
                                        minScale: 1,
                                        maxScale: 6,
                                        panEnabled: true,
                                        scaleEnabled: true,
                                        child: SizedBox(
                                          width: chartWidth,
                                          height: 340,
                                          child: Padding(
                                            padding: const EdgeInsets.fromLTRB(
                                              12,
                                              20,
                                              16,
                                              16,
                                            ),
                                            child: LineChart(
                                              _buildChartData(
                                                context,
                                                points,
                                                config.accent,
                                                config.unit,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              },
                            )
                          : appInfoStrip(
                              context: context,
                              title: 'История ещё не накоплена',
                              body:
                                  'Пока в локальной базе нет точек для этого графика. Вернись позже после получения новых данных.',
                              tone: AppPanelTone.soft,
                            ),
                    ),
                    const SizedBox(height: AppTokens.space14),
                    appPanel(
                      context: context,
                      tone: AppPanelTone.soft,
                      eyebrow: 'комментарий',
                      title: 'О данных',
                      body: config.note,
                      child: const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<_SeriesPoint> _buildPoints(List<int> values, Duration step) {
    final endTime = DateTime.now();
    return values.asMap().entries.map((entry) {
      final reverseOffset = values.length - 1 - entry.key;
      final delta = Duration(milliseconds: step.inMilliseconds * reverseOffset);
      return _SeriesPoint(
        x: entry.key.toDouble(),
        y: entry.value.toDouble(),
        time: endTime.subtract(delta),
      );
    }).toList(growable: false);
  }

  LineChartData _buildChartData(
    BuildContext context,
    List<_SeriesPoint> points,
    Color accent,
    String unit,
  ) {
    if (points.isEmpty) {
      return LineChartData(
        minX: 0,
        maxX: 1,
        minY: 0,
        maxY: 1,
        lineBarsData: const <LineChartBarData>[],
      );
    }
    final minY = points.map((item) => item.y).reduce(math.min);
    final maxY = points.map((item) => item.y).reduce(math.max);
    final safeRange = (maxY - minY).abs() < 2 ? 2.0 : maxY - minY;
    final labelStep = points.length <= 10
        ? 1
        : points.length <= 20
            ? 2
            : points.length <= 40
                ? 4
                : 6;

    return LineChartData(
      minX: 0,
      maxX: (points.length - 1).toDouble(),
      minY: minY - (safeRange * 0.12),
      maxY: maxY + (safeRange * 0.18),
      gridData: FlGridData(
        show: true,
        horizontalInterval: math.max(1, safeRange / 4),
        getDrawingHorizontalLine: (_) => const FlLine(
          color: AppTokens.line,
          strokeWidth: 1,
        ),
        getDrawingVerticalLine: (_) => const FlLine(
          color: Color(0x0F172229),
          strokeWidth: 1,
        ),
      ),
      borderData: FlBorderData(
        show: true,
        border: Border.all(color: AppTokens.line),
      ),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        rightTitles: const AxisTitles(
          sideTitles: SideTitles(showTitles: false),
        ),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 42,
            getTitlesWidget: (value, _) => Text(
              value.toStringAsFixed(0),
              style: const TextStyle(
                fontSize: 11,
                color: AppTokens.textSoft,
              ),
            ),
          ),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: 36,
            interval: labelStep.toDouble(),
            getTitlesWidget: (value, _) {
              final index = value.toInt();
              if (index < 0 ||
                  index >= points.length ||
                  index % labelStep != 0) {
                return const SizedBox.shrink();
              }
              return Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  _formatTime(points[index].time),
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTokens.textSoft,
                  ),
                ),
              );
            },
          ),
        ),
      ),
      lineTouchData: LineTouchData(
        handleBuiltInTouches: true,
        touchTooltipData: LineTouchTooltipData(
          tooltipRoundedRadius: 16,
          getTooltipColor: (_) => const Color(0xF0172229),
          getTooltipItems: (spots) {
            return spots.map((spot) {
              final index = spot.x.toInt();
              final point = points[index];
              return LineTooltipItem(
                '${spot.y.toStringAsFixed(0)} $unit\n${_formatTime(point.time, withSeconds: true)}',
                const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.35,
                ),
              );
            }).toList();
          },
        ),
      ),
      lineBarsData: <LineChartBarData>[
        LineChartBarData(
          isCurved: true,
          barWidth: 3,
          color: accent,
          dotData: FlDotData(
            show: points.length <= 16,
          ),
          belowBarData: BarAreaData(
            show: true,
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                accent.withOpacity(0.22),
                accent.withOpacity(0.04),
              ],
            ),
          ),
          spots: points
              .map(
                (point) => FlSpot(point.x, point.y),
              )
              .toList(growable: false),
        ),
      ],
    );
  }

  String _formatTime(DateTime value, {bool withSeconds = false}) {
    final hh = value.hour.toString().padLeft(2, '0');
    final mm = value.minute.toString().padLeft(2, '0');
    if (!withSeconds) {
      return '$hh:$mm';
    }
    final ss = value.second.toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }
}

class _SeriesPoint {
  const _SeriesPoint({
    required this.x,
    required this.y,
    required this.time,
  });

  final double x;
  final double y;
  final DateTime time;
}

class _ModeChip extends StatelessWidget {
  const _ModeChip({required this.mode});

  final ChartDataMode mode;

  @override
  Widget build(BuildContext context) {
    final (background, border, text, label) = switch (mode) {
      ChartDataMode.real => (
          const Color(0x1A46725F),
          const Color(0x2546725F),
          AppTokens.success,
          'real data',
        ),
      ChartDataMode.mixed => (
          const Color(0x1A8A6A53),
          const Color(0x258A6A53),
          AppTokens.control,
          'demo / real',
        ),
      ChartDataMode.demo => (
          const Color(0x1AAE6E44),
          const Color(0x22AE6E44),
          AppTokens.warning,
          'полное demo',
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: text,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.35,
        ),
      ),
    );
  }
}
