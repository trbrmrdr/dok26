import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/layer_ui.dart';

class DataScreen extends BaseScreen {
  const DataScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'Данные';

  @override
  String get subtitle =>
      'Debug-tab по базе и локальному storage: summary, записи, очередь и последние события.';

  @override
  String get kicker => 'storage debug';

  @override
  String get step => 'Данные';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final summary = controller.localDatabaseSummary;
    final serverSync = controller.serverSyncState;
    final hasLatestRecords = controller.latestVitalRecord != null ||
        controller.latestMetricRecord != null ||
        controller.latestLocationRecord != null ||
        controller.latestDeviceStateRecord != null;

    String valueOrDash(String value) => value.trim().isEmpty ? '-' : value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        layerSection(
          context: context,
          title: controller.isViewerOnlyMode
              ? 'Browser storage и локальная очередь'
              : 'SQLite и локальная очередь',
          subtitle:
              'Здесь видно, что реально лежит в базе и сколько данных ещё не ушло дальше.',
          child: layerGroup(<Widget>[
            layerTile(
              title: 'Vitals rows',
              subtitle: 'Всего сохранённых витальных записей.',
              trailing: '${summary.vitalCount}',
            ),
            layerTile(
              title: 'Metric rows',
              subtitle: 'Расширяемые metric-записи: steps и будущие типы.',
              trailing: '${summary.metricCount}',
            ),
            layerTile(
              title: 'Location rows',
              subtitle: 'Всего GPS-точек в локальной базе.',
              trailing: '${summary.locationCount}',
            ),
            layerTile(
              title: 'Device state rows',
              subtitle: 'След состояния устройства и sync trail.',
              trailing: '${summary.deviceStateCount}',
            ),
            layerTile(
              title: 'Pending queue',
              subtitle: controller.localQueueStatusLabel,
              trailing: 'локально',
            ),
            layerTile(
              title: 'Storage split',
              subtitle: controller.cacheStatus,
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Server sync summary',
          subtitle:
              'Диагностический срез по тому, что сервер уже принял от этого клиента.',
          child: layerGroup(<Widget>[
            layerTile(
              title: 'Server device',
              subtitle:
                  'Device id: ${valueOrDash(serverSync.serverDeviceId)}\nReachability: ${valueOrDash(serverSync.lastReachabilityStatus)}',
              trailing: serverSync.isRegistered ? 'registered' : 'нет',
            ),
            layerTile(
              title: 'Accepted chunks',
              subtitle:
                  'GPS: ${valueOrDash(serverSync.lastAcceptedLocationChunkKey)}\nHealth: ${valueOrDash(serverSync.lastAcceptedHealthChunkKey)}\nDevice state: ${valueOrDash(serverSync.lastAcceptedDeviceStateKey)}',
            ),
            layerTile(
              title: 'Pending local rows',
              subtitle: controller.localQueueStatusLabel,
              trailing: 'outbox',
            ),
            layerTile(
              title: 'Last upload status',
              subtitle:
                  'Status: ${valueOrDash(serverSync.lastUploadStatus)}\nAt: ${valueOrDash(controller.formatTimestampLabel(serverSync.lastUploadAtIso))}\nError: ${valueOrDash(serverSync.lastUploadError)}',
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        Wrap(
          spacing: AppTokens.space12,
          runSpacing: AppTokens.space12,
          children: <Widget>[
            SizedBox(
              width: 360,
              child: layerMiniChart(
                context: context,
                title: 'Последние pulse values',
                values: controller.pulseSeriesForSelectedWard(),
                emptyLabel: 'Vitals ещё не получены.',
              ),
            ),
            SizedBox(
              width: 360,
              child: layerMiniChart(
                context: context,
                title: 'GPS accuracy',
                values: controller.locationAccuracySeriesForSelectedWard(),
                emptyLabel: 'GPS-точек ещё нет.',
                lowerIsBetter: true,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Последние сохранённые записи',
          subtitle: 'Быстрый срез по трём типам локальных данных.',
          isEmpty: !hasLatestRecords,
          emptySubtitle:
              'Сохранённых vitals, metrics, GPS или device-state записей пока нет.',
          child: layerGroup(<Widget>[
            _recordTile(
              title: 'Последний vital',
              value: controller.latestVitalRecord == null
                  ? 'ещё не получен'
                  : '${controller.formatVitalHeadline(controller.latestVitalRecord!)} · ${controller.formatVitalDetail(controller.latestVitalRecord!)}',
            ),
            _recordTile(
              title: 'Последний metric',
              value: controller.latestMetricRecord == null
                  ? 'ещё не получен'
                  : '${controller.formatMetricHeadline(controller.latestMetricRecord!)} · ${controller.formatMetricDetail(controller.latestMetricRecord!)}',
            ),
            _recordTile(
              title: 'Последний GPS',
              value: controller.latestLocationRecord == null
                  ? 'ещё не получен'
                  : '${controller.latestLocationRecord!.coordinateLabel} · ${controller.latestLocationRecord!.accuracyM.toStringAsFixed(0)} м · ${controller.formatTimestampLabel(controller.latestLocationRecord!.measuredAtIso)}',
            ),
            _recordTile(
              title: 'Последний device state',
              value: controller.latestDeviceStateRecord == null
                  ? 'ещё не получен'
                  : '${controller.latestDeviceStateRecord!.syncState} · ${controller.latestDeviceStateRecord!.statusText} · ${controller.formatTimestampLabel(controller.latestDeviceStateRecord!.recordedAtIso)}',
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Функции базы',
          subtitle:
              'Debug-действия только для данных и storage. GPS capture перенесён в отдельный таб GPS.',
          child: layerActionButton(
            label: 'Очистить локальные данные',
            onPressed: controller.clearLocalStoredData,
            tone: LayerButtonTone.danger,
          ),
        ),
      ],
    );
  }

  Widget _recordTile({
    required String title,
    required String value,
  }) {
    return layerTile(
      title: title,
      subtitle: value,
    );
  }
}
