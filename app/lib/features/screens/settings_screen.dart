import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/forms.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';

class SettingsScreen extends BaseScreen {
  const SettingsScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'Настройки приложения и слоёв';

  @override
  String get subtitle =>
      'Здесь собраны server/cache state, sync policy, push settings и флаги для дальнейшей native-реализации.';

  @override
  String get kicker => 'system settings';

  @override
  String get step => 'Настройки';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final settings = controller.snapshot.settings;
    final binding = controller.deviceBinding;

    AppSettings mutate({
      bool? pushEnabled,
      bool? telegramFallback,
      bool? geofenceAlerts,
      bool? weeklyDigest,
      int? latestSyncMinutes,
      int? historySyncMinutes,
      bool? alertsInstantly,
    }) {
      return settings.copyWith(
        pushEnabled: pushEnabled,
        telegramFallback: telegramFallback,
        geofenceAlerts: geofenceAlerts,
        weeklyDigest: weeklyDigest,
        latestSyncMinutes: latestSyncMinutes,
        historySyncMinutes: historySyncMinutes,
        alertsInstantly: alertsInstantly,
      );
    }

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          eyebrow: 'system state',
          title: 'Server и local cache',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              detailRow(
                  label: 'Server', value: controller.serverRuntime.statusLine),
              detailRow(
                  label: 'Последний boot',
                  value: controller.serverRuntime.lastBootLabel),
              detailRow(label: 'Cache', value: controller.cacheStatus),
              detailRow(
                label: 'Активный connector',
                value: binding == null
                    ? 'ещё не подключён'
                    : '${binding.adapterLabel} · ${binding.layerLabel}',
              ),
              actionButton(
                context: context,
                label: 'Перезапустить server listener',
                onPressed: () {
                  controller.simulateServerRestore();
                },
                tone: AppActionTone.ghost,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'sync policy',
          title: 'Частота синхронизации для MVP',
          child: Column(
            children: <Widget>[
              appSelectField(
                label: 'Latest sync',
                value: '${settings.latestSyncMinutes}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                      latestSyncMinutes: int.tryParse(value ?? '') ??
                          settings.latestSyncMinutes),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '5', child: Text('Каждые 5 минут')),
                  DropdownMenuItem(value: '10', child: Text('Каждые 10 минут')),
                  DropdownMenuItem(value: '15', child: Text('Каждые 15 минут')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'History backfill',
                value: '${settings.historySyncMinutes}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                      historySyncMinutes: int.tryParse(value ?? '') ??
                          settings.historySyncMinutes),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '15', child: Text('Каждые 15 минут')),
                  DropdownMenuItem(value: '30', child: Text('Каждые 30 минут')),
                  DropdownMenuItem(value: '60', child: Text('Каждый час')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Тревоги отправлять сразу',
                value: settings.alertsInstantly,
                onChanged: (value) =>
                    controller.updateSettings(mutate(alertsInstantly: value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'app toggles',
          title: 'Push и каналы уведомлений',
          child: Column(
            children: <Widget>[
              appToggleTile(
                label: 'Push notifications',
                value: settings.pushEnabled,
                onChanged: (value) =>
                    controller.updateSettings(mutate(pushEnabled: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Telegram fallback',
                value: settings.telegramFallback,
                onChanged: (value) =>
                    controller.updateSettings(mutate(telegramFallback: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Geofence alerts',
                value: settings.geofenceAlerts,
                onChanged: (value) =>
                    controller.updateSettings(mutate(geofenceAlerts: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Weekly digest',
                value: settings.weeklyDigest,
                onChanged: (value) =>
                    controller.updateSettings(mutate(weeklyDigest: value)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
