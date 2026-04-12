import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/ward.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import 'app_routes.dart';

class WardsScreen extends BaseScreen {
  const WardsScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  ScreenBranch get branch => ScreenBranch.trust;

  @override
  String get title => 'Список людей работает как экран приложения';

  @override
  String get subtitle =>
      'Карточки кликабельны, текущий профиль выделяется, новый тестовый носитель добавляется в один тап.';

  @override
  String get kicker => 'wards list';

  @override
  String get step => 'Люди';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final wards = controller.snapshot.wards;
    final selected = controller.selectedWard;

    return Column(
      children: <Widget>[
        adaptiveTileGrid(
          children: <Widget>[
            metricTile(
              context: context,
              label: 'Всего профилей',
              value: '${wards.length}',
              note: 'активные связи',
            ),
            metricTile(
              context: context,
              label: 'Текущий фокус',
              value: '${selected.lastPulse} bpm',
              note: '${selected.name} · ${selected.syncAge}',
            ),
          ],
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'наблюдение',
          title: 'Активные профили',
          child: Column(
            children: wards.map((ward) {
              WardAlert? latestAlert;
              for (final alert in ward.alerts) {
                if (alert.status == AlertState.newAlert) {
                  latestAlert = alert;
                  break;
                }
              }
              return Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space12),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  child: InkWell(
                    onTap: () {
                      controller.selectWard(ward.id);
                      onNavigate(AppRoutes.monitor);
                    },
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    child: Container(
                      width: double.infinity,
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
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      ward.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: AppTokens.space4),
                                    Text(
                                      '${ward.relation} · ${ward.note}',
                                      style: const TextStyle(
                                        color: AppTokens.textSoft,
                                        height: 1.4,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: AppTokens.space12),
                              statusBadge(
                                label: latestAlert != null
                                    ? 'alert'
                                    : ward.online
                                        ? 'online'
                                        : 'offline',
                                tone: latestAlert != null
                                    ? AppBadgeTone.critical
                                    : ward.online
                                        ? AppBadgeTone.online
                                        : AppBadgeTone.warn,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space12),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: <Widget>[
                              Text('${ward.lastPulse} bpm'),
                              Text(
                                ward.syncAge,
                                style:
                                    const TextStyle(color: AppTokens.textSoft),
                              ),
                              Text(
                                '${ward.batteryPct}%',
                                style:
                                    const TextStyle(color: AppTokens.textSoft),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: 'Добавить тестовый профиль',
          onPressed: controller.addDemoWard,
        ),
        const SizedBox(height: AppTokens.space10),
        actionButton(
          context: context,
          label: 'Открыть карточку человека',
          onPressed: () => onNavigate(AppRoutes.medicalCard),
          tone: AppActionTone.secondary,
        ),
      ],
    );
  }
}
