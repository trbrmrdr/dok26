import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/forms.dart';
import '../../core/models/runtime_store_state.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import 'app_routes.dart';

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
      'Здесь только реальный runtime: локальная база, GPS policy, уведомления и состояние фонового сбора.';

  @override
  String get kicker => 'system settings';

  @override
  String get step => 'Настройки';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final settings = controller.settings;
    final binding = controller.activeDevice;
    final dbSummary = controller.localDatabaseSummary;
    final latestVital = controller.latestVitalRecord;
    final latestLocation = controller.latestLocationRecord;
    final latestDeviceState = controller.latestDeviceStateRecord;

    AppSettings mutate({
      bool? pushEnabled,
      bool? telegramFallback,
      bool? geofenceAlerts,
      bool? weeklyDigest,
      int? latestSyncMinutes,
      int? historySyncMinutes,
      bool? alertsInstantly,
      int? gpsIntervalMinutes,
      int? gpsAccuracyTargetM,
      int? gpsRetryPoorAccuracyMinutes,
      int? gpsMinDistanceM,
      bool? notifyNewData,
      bool? notifyUploadSuccess,
      bool? notifyManualSyncNeeded,
      bool? notifyAppRestartedDev,
    }) {
      return settings.copyWith(
        pushEnabled: pushEnabled,
        telegramFallback: telegramFallback,
        geofenceAlerts: geofenceAlerts,
        weeklyDigest: weeklyDigest,
        latestSyncMinutes: latestSyncMinutes,
        historySyncMinutes: historySyncMinutes,
        alertsInstantly: alertsInstantly,
        gpsIntervalMinutes: gpsIntervalMinutes,
        gpsAccuracyTargetM: gpsAccuracyTargetM,
        gpsRetryPoorAccuracyMinutes: gpsRetryPoorAccuracyMinutes,
        gpsMinDistanceM: gpsMinDistanceM,
        notifyNewData: notifyNewData,
        notifyUploadSuccess: notifyUploadSuccess,
        notifyManualSyncNeeded: notifyManualSyncNeeded,
        notifyAppRestartedDev: notifyAppRestartedDev,
      );
    }

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          tone: AppPanelTone.accent,
          eyebrow: 'local sqlite',
          title: 'Локальная база данных',
          body:
              'Vitals, GPS и device trail пишутся в SQLite. До серверного этапа данные остаются локально, чтобы их можно было проверить на телефоне.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              detailRow(label: 'Vitals rows', value: '${dbSummary.vitalCount}'),
              detailRow(
                  label: 'Location rows', value: '${dbSummary.locationCount}'),
              detailRow(
                label: 'Device rows',
                value: '${dbSummary.deviceStateCount}',
              ),
              detailRow(
                label: 'Pending vitals',
                value: '${dbSummary.pendingVitalCount}',
              ),
              detailRow(
                label: 'Pending locations',
                value: '${dbSummary.pendingLocationCount}',
              ),
              detailRow(
                label: 'Pending device rows',
                value: '${dbSummary.pendingDeviceStateCount}',
              ),
              detailRow(
                label: 'Последний vital',
                value: latestVital == null
                    ? 'ещё не записывался'
                    : '${latestVital.pulse} bpm · SpO2 ${latestVital.spo2}% · ${formatRuntimeTimestampLabel(latestVital.measuredAtIso)}',
              ),
              detailRow(
                label: 'Последний GPS',
                value: latestLocation == null
                    ? 'ещё не записывался'
                    : '${latestLocation.coordinateLabel} · ${latestLocation.accuracyM.toStringAsFixed(0)} м · ${formatRuntimeTimestampLabel(latestLocation.measuredAtIso)}',
              ),
              detailRow(
                label: 'Последний device state',
                value: latestDeviceState == null
                    ? 'ещё не записывался'
                    : '${latestDeviceState.syncState} · ${latestDeviceState.isConnected ? 'connected' : 'offline'} · ${formatRuntimeTimestampLabel(latestDeviceState.recordedAtIso)}',
              ),
              if (latestDeviceState != null)
                detailRow(
                  label: 'Device detail',
                  value: latestDeviceState.statusText,
                ),
              detailRow(
                label: 'Bluetooth',
                value: controller.isBluetoothEnabled ? 'включён' : 'выключен',
              ),
              detailRow(
                label: 'Notifications',
                value: controller.areNotificationsEnabled
                    ? 'разрешены'
                    : 'нужна ручная выдача',
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Снять GPS сейчас',
                onPressed: () {
                  controller.captureCurrentLocation();
                },
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Очистить локальную SQLite',
                onPressed: () {
                  controller.clearLocalStoredData();
                },
                tone: AppActionTone.ghost,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'system state',
          title: 'Локальный runtime',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              detailRow(label: 'Режим', value: 'локальный runtime без сервера'),
              detailRow(
                label: 'Runtime service',
                value: controller.platformRuntime.runtimeServiceActive
                    ? 'активен'
                    : 'не активен',
              ),
              detailRow(
                label: 'Service heartbeat',
                value: controller.platformRuntime.runtimeServiceHeartbeatAtIso ==
                        null
                    ? 'ещё не было'
                    : formatRuntimeTimestampLabel(
                        controller.platformRuntime.runtimeServiceHeartbeatAtIso,
                      ),
              ),
              detailRow(
                label: 'Service reason',
                value:
                    controller.platformRuntime.runtimeServiceReason ?? 'ещё нет',
              ),
              detailRow(
                label: 'Активное устройство',
                value: binding == null
                    ? 'ещё не подключено'
                    : '${binding.watchModel} · ${binding.adapterLabel}',
              ),
              detailRow(label: 'Хранилище', value: controller.cacheStatus),
              detailRow(
                label: 'Последний runtime sync',
                value: binding?.lastSyncAtIso == null
                    ? 'ещё не было'
                    : formatRuntimeTimestampLabel(binding!.lastSyncAtIso),
              ),
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Открыть устройства',
                onPressed: () => onNavigate(AppRoutes.devicesLab),
                tone: AppActionTone.secondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'device runtime',
          title: 'Состояние устройства',
          body:
              'До серверного этапа ориентируемся на реальный `device_state_samples` в SQLite и текущее активное устройство.',
          child: AppDisclosurePanel(
            title: 'Последний device state',
            body:
                'Показываем только реальные локальные device-state записи. Отдельный runtime trail больше не используется.',
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                detailRow(
                  label: 'Активное устройство',
                  value: binding == null
                      ? 'ещё не привязано'
                      : '${binding.watchModel} · ${binding.adapterLabel}',
                ),
                detailRow(
                  label: 'Pending vitals',
                  value: '${dbSummary.pendingVitalCount}',
                ),
                detailRow(
                  label: 'Pending location',
                  value: '${dbSummary.pendingLocationCount}',
                ),
                detailRow(
                  label: 'Pending device rows',
                  value: '${dbSummary.pendingDeviceStateCount}',
                ),
                detailRow(
                  label: 'Последний device state',
                  value: latestDeviceState == null
                      ? 'ещё не было'
                      : formatRuntimeTimestampLabel(
                          latestDeviceState.recordedAtIso,
                        ),
                ),
                detailRow(
                  label: 'Device trail',
                  value: latestDeviceState?.statusText ?? 'ещё не было',
                ),
                detailRow(
                  label: 'Последний device state',
                  value: latestDeviceState == null
                      ? 'ещё не было'
                      : formatRuntimeTimestampLabel(
                          latestDeviceState.recordedAtIso,
                        ),
                ),
                const SizedBox(height: AppTokens.space10),
                appInfoStrip(
                  context: context,
                  title: 'Текущее состояние',
                  body: latestDeviceState?.statusText ??
                      'Device trail появится после первого scan/pair/sync.',
                  tone: AppPanelTone.soft,
                ),
                if (latestDeviceState != null) ...<Widget>[
                  const SizedBox(height: AppTokens.space12),
                  const Text(
                    'Ключевые поля',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.text,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  detailRow(
                    label: 'Sync state',
                    value: latestDeviceState.syncState,
                  ),
                  detailRow(
                    label: 'Connected',
                    value: latestDeviceState.isConnected ? 'да' : 'нет',
                  ),
                  detailRow(
                    label: 'Battery',
                    value: latestDeviceState.batteryPct?.toString() ?? 'нет',
                  ),
                ],
              ],
            ),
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
          tone: AppPanelTone.soft,
          eyebrow: 'gps policy',
          title: 'Позиционирование и точность',
          body:
              'Настройки уже влияют на GPS capture policy: целевая точность, интервал и retry при плохой точности.',
          child: Column(
            children: <Widget>[
              appInfoStrip(
                context: context,
                title: 'Целевая логика',
                body:
                    'Держим обычный опрос раз в 10 минут, пытаемся попасть в точность 100–200 м и делаем более частый retry, если точность плохая.',
                tone: AppPanelTone.soft,
              ),
              const SizedBox(height: AppTokens.space12),
              if (latestLocation != null)
                appInfoStrip(
                  context: context,
                  title: 'Последняя сохранённая точка',
                  body:
                      '${latestLocation.coordinateLabel}\naccuracy ${latestLocation.accuracyM.toStringAsFixed(0)} м · ${formatRuntimeTimestampLabel(latestLocation.measuredAtIso)}',
                  tone: AppPanelTone.soft,
                ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Интервал GPS',
                value: '${settings.gpsIntervalMinutes}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                    gpsIntervalMinutes: int.tryParse(value ?? '') ??
                        settings.gpsIntervalMinutes,
                  ),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '5', child: Text('Каждые 5 минут')),
                  DropdownMenuItem(value: '10', child: Text('Каждые 10 минут')),
                  DropdownMenuItem(value: '15', child: Text('Каждые 15 минут')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Целевая точность',
                value: '${settings.gpsAccuracyTargetM}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                    gpsAccuracyTargetM: int.tryParse(value ?? '') ??
                        settings.gpsAccuracyTargetM,
                  ),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '100', child: Text('100 м')),
                  DropdownMenuItem(value: '150', child: Text('150 м')),
                  DropdownMenuItem(value: '200', child: Text('200 м')),
                  DropdownMenuItem(value: '300', child: Text('300 м')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Retry при плохой точности',
                value: '${settings.gpsRetryPoorAccuracyMinutes}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                    gpsRetryPoorAccuracyMinutes: int.tryParse(value ?? '') ??
                        settings.gpsRetryPoorAccuracyMinutes,
                  ),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '1', child: Text('Через 1 минуту')),
                  DropdownMenuItem(value: '3', child: Text('Через 3 минуты')),
                  DropdownMenuItem(value: '5', child: Text('Через 5 минут')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Минимальная дистанция',
                value: '${settings.gpsMinDistanceM}',
                onChanged: (value) => controller.updateSettings(
                  mutate(
                    gpsMinDistanceM:
                        int.tryParse(value ?? '') ?? settings.gpsMinDistanceM,
                  ),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: '25', child: Text('25 м')),
                  DropdownMenuItem(value: '50', child: Text('50 м')),
                  DropdownMenuItem(value: '100', child: Text('100 м')),
                  DropdownMenuItem(value: '200', child: Text('200 м')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              actionButton(
                context: context,
                label: 'Получить GPS сейчас',
                onPressed: () {
                  controller.captureCurrentLocation();
                },
                tone: AppActionTone.secondary,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'notifications',
          title: 'Локальные уведомления',
          body:
              'Без dev-spam: новые данные, нужен ручной sync и уведомление после ребута. Успешная отправка пригодится после серверного этапа.',
          child: Column(
            children: <Widget>[
              appToggleTile(
                label: 'Уведомлять о новых данных',
                hint:
                    'Показывать локальное уведомление, когда пришёл новый пакет данных.',
                value: settings.notifyNewData,
                onChanged: (value) =>
                    controller.updateSettings(mutate(notifyNewData: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Уведомлять об успешной отправке',
                hint:
                    'Сработает после серверного этапа. Сейчас можно только проверить превью.',
                value: settings.notifyUploadSuccess,
                onChanged: (value) => controller.updateSettings(
                  mutate(notifyUploadSuccess: value),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Уведомлять о ручной синхронизации',
                hint:
                    'Если данные устарели, приложение позже покажет, что нужно открыть companion app и сделать refresh.',
                value: settings.notifyManualSyncNeeded,
                onChanged: (value) => controller.updateSettings(
                  mutate(notifyManualSyncNeeded: value),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Уведомлять после ребута',
                hint:
                    'Только для разработки: приложение поднялось после перезапуска телефона.',
                value: settings.notifyAppRestartedDev,
                onChanged: (value) => controller.updateSettings(
                  mutate(notifyAppRestartedDev: value),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              adaptiveTileGrid(
                compactColumns: 1,
                children: <Widget>[
                  actionButton(
                    context: context,
                    label: 'Проверить: новые данные',
                    tone: AppActionTone.secondary,
                    onPressed: () =>
                        controller.sendNotificationPreview('new_data'),
                  ),
                  actionButton(
                    context: context,
                    label: 'Проверить: ручной sync',
                    tone: AppActionTone.secondary,
                    onPressed: () =>
                        controller.sendNotificationPreview('manual_sync'),
                  ),
                  actionButton(
                    context: context,
                    label: 'Проверить: отправка',
                    tone: AppActionTone.ghost,
                    onPressed: () =>
                        controller.sendNotificationPreview('upload_success'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'навигация',
          title: 'Уведомления теперь в профиле',
          body:
              'Быстрые push-настройки и каналы уведомлений вынесены в профиль, чтобы устройство и доступы не раздували экран.',
          child: Column(
            children: <Widget>[
              actionButton(
                context: context,
                label: 'Открыть профиль',
                onPressed: () => onNavigate(AppRoutes.profile),
                tone: AppActionTone.secondary,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
