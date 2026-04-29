import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/app_permission.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/layer_ui.dart';
import '../widgets/permission_center_sheet.dart';

class GpsScreen extends BaseScreen {
  const GpsScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'GPS';

  @override
  String get subtitle =>
      'Debug-tab по координатам: качество точки, policy state, retry и лог последних GPS-записей.';

  @override
  String get kicker => 'gps debug';

  @override
  String get step => 'GPS';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final locationPermission =
        controller.permissionStateForId('android.location');
    final backgroundPermission =
        controller.permissionStateForId('android.background_location');
    final recentLocations = controller.recentLocationRecords;
    final showPermissionController = !controller.isViewerOnlyMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        layerSection(
          context: context,
          title: 'Состояние GPS',
          subtitle:
              'Базовая сводка по последней точке, точности и следующей проверке policy.',
          child: layerGroup(<Widget>[
            layerTile(
              title: 'Последняя точка',
              subtitle: controller.latestLocationRecord == null
                  ? 'ещё не получена'
                  : '${controller.latestLocationRecord!.coordinateLabel} · ${controller.latestLocationMeasuredLabel}',
            ),
            layerTile(
              title: 'Качество точки',
              subtitle: controller.latestLocationQualityLabel,
              trailing: controller.latestLocationRecord == null
                  ? 'нет'
                  : '${controller.latestLocationRecord!.accuracyM.toStringAsFixed(0)} м',
            ),
            layerTile(
              title: 'Следующая GPS-проверка',
              subtitle: controller.nextGpsCheckLabel,
              trailing: controller.headlessRuntimeOwnsCollection
                  ? 'headless'
                  : 'ui policy',
            ),
            layerTile(
              title: 'Retry state',
              subtitle: controller.gpsRetryStateLabel,
              trailing:
                  '${controller.settings.gpsRetryPoorAccuracySeconds} сек',
            ),
            layerTile(
              title: 'Runtime service',
              subtitle: controller.platformRuntime.runtimeServiceReason ??
                  'причина ещё не зафиксирована',
              trailing: controller.runtimeServiceCollectionLabel,
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        if (showPermissionController) ...<Widget>[
          layerSection(
            context: context,
            title: 'Разрешения GPS',
            subtitle:
                'Если статус блокирует работу GPS, открывайте Permission Center или системные настройки.',
            child: Column(
              children: <Widget>[
                layerGroup(<Widget>[
                  _permissionTile(locationPermission),
                  _permissionTile(backgroundPermission),
                ]),
                const SizedBox(height: AppTokens.space12),
                Wrap(
                  spacing: AppTokens.space10,
                  runSpacing: AppTokens.space10,
                  children: <Widget>[
                    layerActionButton(
                      label: 'Permission Center',
                      onPressed: () => openPermissionCenter(
                        context: context,
                        controller: controller,
                      ),
                      tone: LayerButtonTone.outline,
                      expand: false,
                    ),
                    layerActionButton(
                      label: 'Открыть геолокацию',
                      onPressed: controller.openLocationSettings,
                      tone: LayerButtonTone.subtle,
                      expand: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
        ],
        layerSection(
          context: context,
          title: 'Действия',
          subtitle:
              'Ручной захват GPS и обновление системного состояния. Эти действия нужны для живой проверки на девайсе.',
          child: Wrap(
            spacing: AppTokens.space10,
            runSpacing: AppTokens.space10,
            children: <Widget>[
              layerActionButton(
                label: 'Снять GPS сейчас',
                onPressed: controller.captureCurrentLocation,
                expand: false,
              ),
              layerActionButton(
                label: 'Обновить system state',
                onPressed: controller.refreshSystemPermissionState,
                tone: LayerButtonTone.outline,
                expand: false,
              ),
              layerActionButton(
                label: 'Сформировать SOS пакет',
                onPressed: controller.triggerSos,
                tone: LayerButtonTone.danger,
                expand: false,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerMiniChart(
          context: context,
          title: 'GPS accuracy timeline',
          values: controller.locationAccuracySeriesForSelectedWard(),
          emptyLabel: 'Истории GPS-точек пока нет.',
          lowerIsBetter: true,
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Последние GPS-записи',
          subtitle:
              'Что реально было сохранено: время точки, координаты, точность и провайдер.',
          child: recentLocations.isEmpty
              ? const Text(
                  'GPS-записей пока нет.',
                  style: TextStyle(color: AppTokens.textSoft),
                )
              : layerGroup(
                  recentLocations
                      .map(
                        (record) => layerTile(
                          title: record.coordinateLabel,
                          subtitle:
                              '${controller.formatTimestampLabel(record.measuredAtIso)} · accuracy ${record.accuracyM.toStringAsFixed(0)} м · ${record.provider}',
                        ),
                      )
                      .toList(growable: false),
                ),
        ),
      ],
    );
  }

  Widget _permissionTile(AppPermissionState permission) {
    return layerTile(
      title: permission.definition.title,
      subtitle: permission.statusNote,
      trailing: permission.statusLabel,
    );
  }
}
