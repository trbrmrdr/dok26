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
      'Здесь собраны server/cache state, sync policy, push settings и флаги для дальнейшей native-реализации.';

  @override
  String get kicker => 'system settings';

  @override
  String get step => 'Настройки';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final settings = controller.snapshot.settings;
    final binding = controller.activeDevice;
    final runtimeStore = controller.runtimeStore;
    final dbSummary = controller.localDatabaseSummary;
    final latestVital = controller.latestVitalRecord;
    final latestLocation = controller.latestLocationRecord;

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
              'Vitals и GPS теперь пишутся в отдельную SQLite-базу. Пока данные не чистим после ack, чтобы видеть полный dev-trail.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              detailRow(label: 'Vitals rows', value: '${dbSummary.vitalCount}'),
              detailRow(
                  label: 'Location rows', value: '${dbSummary.locationCount}'),
              detailRow(
                label: 'Pending vitals',
                value: '${dbSummary.pendingVitalCount}',
              ),
              detailRow(
                label: 'Pending locations',
                value: '${dbSummary.pendingLocationCount}',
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
              const SizedBox(height: AppTokens.space10),
              actionButton(
                context: context,
                label: 'Снять GPS сейчас',
                onPressed: () {
                  controller.captureCurrentLocation();
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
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
          eyebrow: 'runtime store',
          title: 'Локальная очередь и служебные события',
          body:
              'Это переходный trail поверх SQLite-базы. Здесь видно события клиента, а реальные vitals/location уже лежат отдельно в базе.',
          child: AppDisclosurePanel(
            title: 'Очереди, ack и последние события',
            body:
                'Для web и Android блок одинаковый. Очередь и события пока остаются здесь, а реальные записи уже живут в SQLite.',
            initiallyExpanded: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                detailRow(
                  label: 'Активное устройство',
                  value: runtimeStore.activeDeviceSummary,
                ),
                detailRow(
                  label: 'Pending vitals',
                  value: '${runtimeStore.pendingVitalCount}',
                ),
                detailRow(
                  label: 'Pending location',
                  value: '${runtimeStore.pendingLocationCount}',
                ),
                detailRow(
                  label: 'Всего queued vitals',
                  value: '${runtimeStore.totalVitalsQueued}',
                ),
                detailRow(
                  label: 'Всего queued locations',
                  value: '${runtimeStore.totalLocationsQueued}',
                ),
                detailRow(
                  label: 'Ack batches',
                  value: '${runtimeStore.totalUploadsAcked}',
                ),
                detailRow(
                  label: 'Последний queue',
                  value: runtimeStore.lastQueuedLabel,
                ),
                detailRow(
                  label: 'Последний ack',
                  value: runtimeStore.lastAckLabel,
                ),
                detailRow(
                  label: 'Последнее событие',
                  value: runtimeStore.lastEventLabel,
                ),
                const SizedBox(height: AppTokens.space10),
                appInfoStrip(
                  context: context,
                  title: 'Текущее состояние',
                  body: runtimeStore.lastEventMessage,
                  tone: AppPanelTone.soft,
                ),
                if (runtimeStore.recentEvents.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppTokens.space12),
                  const Text(
                    'Последние события',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTokens.text,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  ...runtimeStore.recentEvents.take(4).map(
                        (event) => Padding(
                          padding:
                              const EdgeInsets.only(bottom: AppTokens.space8),
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(AppTokens.space12),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.72),
                              borderRadius:
                                  BorderRadius.circular(AppTokens.radiusMd),
                              border: Border.all(color: AppTokens.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  event.code,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: AppTokens.textSoft,
                                  ),
                                ),
                                const SizedBox(height: AppTokens.space4),
                                Text(
                                  event.message,
                                  style: const TextStyle(
                                    height: 1.45,
                                    color: AppTokens.text,
                                  ),
                                ),
                                const SizedBox(height: AppTokens.space4),
                                Text(
                                  event.occurredAtLabel,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppTokens.textSoft,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                ],
                const SizedBox(height: AppTokens.space10),
                actionButton(
                  context: context,
                  label: 'Очистить runtime trail',
                  onPressed: () {
                    controller.clearRuntimeQueueTrail();
                  },
                  tone: AppActionTone.ghost,
                ),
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
          eyebrow: 'dev notifications',
          title: 'Служебные уведомления',
          body:
              'Это пока frontend policy. Реальный native notification layer будет подключён отдельным этапом.',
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
                    'Нужно для контроля интеграции, чтобы видеть, что пакет ушёл на сервер и подтвердился.',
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
