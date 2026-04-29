import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/forms.dart';
import '../../core/services/app_environment.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/layer_ui.dart';
import '../widgets/permission_center_sheet.dart';

class ProfileScreen extends BaseScreen {
  const ProfileScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'Профиль';

  @override
  String get subtitle =>
      'Один экран под release: профиль, связь, уведомления, разрешения и тайминги синхронизации.';

  @override
  String get kicker => 'release settings';

  @override
  String get step => 'Профиль';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final control = controller.controlForm;
    final trust = controller.trustForm;
    final settings = controller.settings;
    final serverSync = controller.serverSyncState;
    final permissions = controller.currentFlowPermissions;
    final showPermissionController = !controller.isViewerOnlyMode;

    AppSettings mutateSettings({
      bool? pushEnabled,
      bool? telegramFallback,
      bool? geofenceAlerts,
      bool? weeklyDigest,
      int? latestSyncMinutes,
      int? historySyncMinutes,
      int? gpsIntervalMinutes,
      int? gpsAccuracyTargetM,
      int? gpsRetryPoorAccuracyMinutes,
      int? gpsMinDistanceM,
      bool? uploadEnabled,
      String? serverBaseUrl,
      String? serverIngestKey,
      String? serverDeviceKey,
      String? serverStableDeviceKey,
      int? uploadIntervalMinutes,
      int? uploadMaxBatchAgeMinutes,
      int? uploadTargetChunkSize,
      int? uploadMaxChunkSize,
      bool? notifyNewData,
      bool? notifyManualSyncNeeded,
      bool? notifyAppRestartedDev,
      bool? allowDemoData,
    }) {
      return settings.copyWith(
        pushEnabled: pushEnabled,
        telegramFallback: telegramFallback,
        geofenceAlerts: geofenceAlerts,
        weeklyDigest: weeklyDigest,
        latestSyncMinutes: latestSyncMinutes,
        historySyncMinutes: historySyncMinutes,
        gpsIntervalMinutes: gpsIntervalMinutes,
        gpsAccuracyTargetM: gpsAccuracyTargetM,
        gpsRetryPoorAccuracyMinutes: gpsRetryPoorAccuracyMinutes,
        gpsMinDistanceM: gpsMinDistanceM,
        uploadEnabled: uploadEnabled,
        serverBaseUrl: serverBaseUrl,
        serverIngestKey: serverIngestKey,
        serverDeviceKey: serverDeviceKey,
        serverStableDeviceKey: serverStableDeviceKey,
        uploadIntervalMinutes: uploadIntervalMinutes,
        uploadMaxBatchAgeMinutes: uploadMaxBatchAgeMinutes,
        uploadTargetChunkSize: uploadTargetChunkSize,
        uploadMaxChunkSize: uploadMaxChunkSize,
        notifyNewData: notifyNewData,
        notifyManualSyncNeeded: notifyManualSyncNeeded,
        notifyAppRestartedDev: notifyAppRestartedDev,
        allowDemoData: allowDemoData,
      );
    }

    String normalizedChannel(String value) {
      if (value == 'push_telegram') {
        return 'telegram';
      }
      return value;
    }

    int clampToMin(int current, int delta, int min) {
      final next = current + delta;
      return next < min ? min : next;
    }

    int clampBetween(int current, int delta, int min, int max) {
      final next = current + delta;
      if (next < min) {
        return min;
      }
      if (next > max) {
        return max;
      }
      return next;
    }

    String valueOrDash(String value) => value.trim().isEmpty ? '-' : value;
    final configuredServerUrl = settings.serverBaseUrl.trim();
    final effectiveServerUrl = controller.effectiveServerBaseUrl;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        layerSection(
          context: context,
          title: 'Профиль носителя',
          subtitle:
              'Базовые данные носителя и экстренные контакты. Всё хранится локально и переживает перезапуск.',
          child: Column(
            children: <Widget>[
              layerTextField(
                label: 'ФИО носителя',
                initialValue: control.fullName,
                onChanged: (value) => controller
                    .updateControlForm(control.copyWith(fullName: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Телефон носителя',
                initialValue: control.phone,
                onChanged: (value) => controller
                    .updateControlForm(control.copyWith(phone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Экстренный контакт',
                initialValue: control.emergencyContact,
                onChanged: (value) => controller.updateControlForm(
                  control.copyWith(emergencyContact: value),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Телефон экстренного контакта',
                initialValue: control.emergencyPhone,
                onChanged: (value) => controller.updateControlForm(
                  control.copyWith(emergencyPhone: value),
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Медицинская заметка',
                initialValue: control.medicalNote,
                maxLines: 3,
                onChanged: (value) => controller.updateControlForm(
                  control.copyWith(medicalNote: value),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Связь и доверенное лицо',
          subtitle:
              'Канал связи, контакт доверенного лица и локальные права на оповещения.',
          child: Column(
            children: <Widget>[
              layerTextField(
                label: 'ФИО доверенного лица',
                initialValue: trust.fullName,
                onChanged: (value) =>
                    controller.updateTrustForm(trust.copyWith(fullName: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Телефон',
                initialValue: trust.phone,
                onChanged: (value) =>
                    controller.updateTrustForm(trust.copyWith(phone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              layerTextField(
                label: 'Email',
                initialValue: trust.email,
                onChanged: (value) =>
                    controller.updateTrustForm(trust.copyWith(email: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              layerSelectField(
                label: 'Тип связи',
                value: trust.relationType,
                onChanged: (value) => controller.updateTrustForm(
                  trust.copyWith(relationType: value ?? trust.relationType),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'parent', child: Text('Родитель')),
                  DropdownMenuItem(value: 'doctor', child: Text('Врач')),
                  DropdownMenuItem(value: 'guardian', child: Text('Опекун')),
                  DropdownMenuItem(
                    value: 'trusted',
                    child: Text('Доверенное лицо'),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              layerSelectField(
                label: 'Основной канал',
                value: normalizedChannel(trust.channel),
                onChanged: (value) => controller.updateTrustForm(
                  trust.copyWith(
                    channel: value ?? normalizedChannel(trust.channel),
                  ),
                ),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'push', child: Text('Push')),
                  DropdownMenuItem(value: 'telegram', child: Text('Telegram')),
                  DropdownMenuItem(value: 'call', child: Text('Звонок')),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              layerGroup(<Widget>[
                layerSwitchTile(
                  title: 'Можно видеть геопозицию',
                  value: trust.canViewLocation,
                  onChanged: (value) => controller.updateTrustForm(
                    trust.copyWith(canViewLocation: value),
                  ),
                ),
                layerSwitchTile(
                  title: 'Можно получать тревоги',
                  value: trust.canReceiveAlerts,
                  onChanged: (value) => controller.updateTrustForm(
                    trust.copyWith(canReceiveAlerts: value),
                  ),
                ),
                layerSwitchTile(
                  title: 'Можно звонить',
                  value: trust.canCall,
                  onChanged: (value) => controller.updateTrustForm(
                    trust.copyWith(canCall: value),
                  ),
                ),
              ]),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        if (showPermissionController) ...<Widget>[
          layerSection(
            context: context,
            title: 'Разрешения и системный доступ',
            subtitle:
                'Здесь только сводка. Детальные действия по запросу разрешений открываются через Permission Center.',
            child: Column(
              children: <Widget>[
                layerGroup(<Widget>[
                  layerTile(
                    title: 'Платформа',
                    subtitle:
                        '${controller.currentPlatformLabel} · ${controller.runtimeServiceCollectionLabel}',
                    trailing:
                        '${controller.blockingPermissions.length} блокирующих',
                  ),
                  ...permissions.map(
                    (item) => layerTile(
                      title: item.definition.title,
                      subtitle: item.statusNote,
                      trailing: item.statusLabel,
                    ),
                  ),
                ]),
                const SizedBox(height: AppTokens.space12),
                layerActionButton(
                  label: 'Открыть Permission Center',
                  onPressed: () => openPermissionCenter(
                    context: context,
                    controller: controller,
                  ),
                  tone: LayerButtonTone.outline,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.space16),
        ],
        layerSection(
          context: context,
          title: 'Уведомления',
          subtitle:
              'Полноширинные переключатели уведомлений и отдельный раскрывающийся блок для расширенных настроек.',
          child: Column(
            children: <Widget>[
              layerGroup(<Widget>[
                layerSwitchTile(
                  title: 'Push notifications',
                  value: settings.pushEnabled,
                  onChanged: (value) => controller.updateSettings(
                    mutateSettings(pushEnabled: value),
                  ),
                ),
                layerSwitchTile(
                  title: 'Telegram fallback',
                  value: settings.telegramFallback,
                  onChanged: (value) => controller.updateSettings(
                    mutateSettings(telegramFallback: value),
                  ),
                ),
                layerSwitchTile(
                  title: 'Geofence alerts',
                  value: settings.geofenceAlerts,
                  onChanged: (value) => controller.updateSettings(
                    mutateSettings(geofenceAlerts: value),
                  ),
                ),
                layerSwitchTile(
                  title: 'Weekly digest',
                  value: settings.weeklyDigest,
                  onChanged: (value) => controller.updateSettings(
                    mutateSettings(weeklyDigest: value),
                  ),
                ),
              ]),
              const SizedBox(height: AppTokens.space10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: const Text(
                  'Расширенные уведомления',
                  style: TextStyle(
                    color: AppTokens.text,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: const Text(
                  'Локальные debug-notifications и превью отправки.',
                  style: TextStyle(color: AppTokens.textSoft),
                ),
                children: <Widget>[
                  layerGroup(<Widget>[
                    layerSwitchTile(
                      title: 'Notify on new data',
                      value: settings.notifyNewData,
                      onChanged: (value) => controller.updateSettings(
                        mutateSettings(notifyNewData: value),
                      ),
                    ),
                    layerSwitchTile(
                      title: 'Notify manual sync needed',
                      value: settings.notifyManualSyncNeeded,
                      onChanged: (value) => controller.updateSettings(
                        mutateSettings(notifyManualSyncNeeded: value),
                      ),
                    ),
                    layerSwitchTile(
                      title: 'Notify app restarted (dev)',
                      value: settings.notifyAppRestartedDev,
                      onChanged: (value) => controller.updateSettings(
                        mutateSettings(notifyAppRestartedDev: value),
                      ),
                    ),
                  ]),
                  const SizedBox(height: AppTokens.space12),
                  Wrap(
                    spacing: AppTokens.space10,
                    runSpacing: AppTokens.space10,
                    children: <Widget>[
                      layerActionButton(
                        label: 'Превью: new data',
                        onPressed: () =>
                            controller.sendNotificationPreview('new_data'),
                        tone: LayerButtonTone.subtle,
                        expand: false,
                      ),
                      layerActionButton(
                        label: 'Превью: manual sync',
                        onPressed: () =>
                            controller.sendNotificationPreview('manual_sync'),
                        tone: LayerButtonTone.subtle,
                        expand: false,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Тайминги и точность',
          subtitle:
              'Частота синхронизации остаётся здесь. Это пользовательский экран, но уже с рабочими runtime-параметрами.',
          child: layerGroup(<Widget>[
            layerStepperTile(
              title: 'Свежесть watch sync',
              subtitle: 'Через сколько минут данные считаются устаревшими.',
              value: settings.latestSyncMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  latestSyncMinutes:
                      clampToMin(settings.latestSyncMinutes, -1, 1),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  latestSyncMinutes: settings.latestSyncMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'Историческая синхронизация',
              subtitle: 'Резервный тайминг истории.',
              value: settings.historySyncMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  historySyncMinutes:
                      clampToMin(settings.historySyncMinutes, -1, 1),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  historySyncMinutes: settings.historySyncMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'GPS interval',
              subtitle: 'Стандартный интервал запроса GPS.',
              value: settings.gpsIntervalMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsIntervalMinutes:
                      clampToMin(settings.gpsIntervalMinutes, -1, 1),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsIntervalMinutes: settings.gpsIntervalMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'GPS accuracy target',
              subtitle: 'Целевая точность для хорошей GPS-точки.',
              value: settings.gpsAccuracyTargetM,
              suffix: ' м',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsAccuracyTargetM:
                      clampToMin(settings.gpsAccuracyTargetM, -10, 10),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsAccuracyTargetM: settings.gpsAccuracyTargetM + 10,
                ),
              ),
            ),
            layerStepperTile(
              title: 'Poor accuracy retry',
              subtitle: 'Как быстро повторять захват при плохой точности.',
              value: settings.gpsRetryPoorAccuracyMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsRetryPoorAccuracyMinutes: clampToMin(
                    settings.gpsRetryPoorAccuracyMinutes,
                    -1,
                    1,
                  ),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsRetryPoorAccuracyMinutes:
                      settings.gpsRetryPoorAccuracyMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'Min distance for save',
              subtitle: 'Минимальная дистанция, чтобы писать новую GPS-точку.',
              value: settings.gpsMinDistanceM,
              suffix: ' м',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsMinDistanceM: clampToMin(settings.gpsMinDistanceM, -10, 0),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsMinDistanceM: settings.gpsMinDistanceM + 10,
                ),
              ),
            ),
            layerSwitchTile(
              title: 'Разрешить demo data',
              subtitle: 'Только для локальной проверки пустых состояний.',
              value: settings.allowDemoData,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(allowDemoData: value),
              ),
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Серверная отправка',
          subtitle:
              'Локальная очередь выгружается чанками. Forced age — настраиваемый тайминг, по умолчанию 1 минута.',
          child: layerGroup(<Widget>[
            layerSwitchTile(
              title: 'Upload enabled',
              subtitle:
                  'Если сервер не задан, сбор всё равно остаётся локальным.',
              value: settings.uploadEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(uploadEnabled: value),
              ),
            ),
            layerTextField(
              label: 'Server URL',
              initialValue: configuredServerUrl.isEmpty
                  ? AppEnvironment.defaultServerBaseUrl
                  : configuredServerUrl,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(serverBaseUrl: value.trim()),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            layerTile(
              title: 'Effective server URL',
              subtitle: effectiveServerUrl,
              trailing: configuredServerUrl.isEmpty ? 'auto' : 'manual',
            ),
            const SizedBox(height: AppTokens.space12),
            layerTextField(
              label: 'Ingest API key',
              initialValue: settings.serverIngestKey,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(serverIngestKey: value.trim()),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            layerTextField(
              label: 'Device key',
              initialValue: settings.serverDeviceKey,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(serverDeviceKey: value.trim()),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            layerTextField(
              label: 'Stable device key override',
              initialValue: settings.serverStableDeviceKey,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(serverStableDeviceKey: value.trim()),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            layerTile(
              title: 'Server registration',
              subtitle:
                  'Device id: ${valueOrDash(serverSync.serverDeviceId)}\nStable key: ${valueOrDash(serverSync.serverStableDeviceKey)}\nRegistered: ${valueOrDash(controller.formatTimestampLabel(serverSync.registeredAtIso))}',
              trailing: serverSync.isRegistered ? 'ok' : 'нет',
            ),
            layerTile(
              title: 'Bootstrap',
              subtitle:
                  'Status: ${valueOrDash(serverSync.lastBootstrapStatus)}\nLast check: ${valueOrDash(controller.formatTimestampLabel(serverSync.lastBootstrapAtIso))}',
            ),
            layerTile(
              title: 'Last upload',
              subtitle:
                  'Status: ${valueOrDash(serverSync.lastUploadStatus)}\nLast run: ${valueOrDash(controller.formatTimestampLabel(serverSync.lastUploadAtIso))}\nError: ${valueOrDash(serverSync.lastUploadError)}',
            ),
            const SizedBox(height: AppTokens.space12),
            layerActionButton(
              label: 'Проверить сервер',
              onPressed: () => controller.checkServerConnection(),
              tone: LayerButtonTone.outline,
            ),
            const SizedBox(height: AppTokens.space12),
            layerStepperTile(
              title: 'Upload interval',
              subtitle: 'Как часто проверять локальную очередь.',
              value: settings.uploadIntervalMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  uploadIntervalMinutes:
                      clampToMin(settings.uploadIntervalMinutes, -1, 1),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  uploadIntervalMinutes: settings.uploadIntervalMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'Forced pending age',
              subtitle:
                  'Через сколько минут отправлять даже маленький пакет. Дефолт: 1 мин.',
              value: settings.uploadMaxBatchAgeMinutes,
              suffix: ' мин',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  uploadMaxBatchAgeMinutes:
                      clampToMin(settings.uploadMaxBatchAgeMinutes, -1, 1),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  uploadMaxBatchAgeMinutes:
                      settings.uploadMaxBatchAgeMinutes + 1,
                ),
              ),
            ),
            layerStepperTile(
              title: 'Target chunk size',
              subtitle:
                  'При таком количестве pending-записей отправляем пачку.',
              value: settings.uploadTargetChunkSize,
              suffix: ' rec',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  uploadTargetChunkSize:
                      clampBetween(settings.uploadTargetChunkSize, -1, 1, 30),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  uploadTargetChunkSize:
                      clampBetween(settings.uploadTargetChunkSize, 1, 1, 30),
                ),
              ),
            ),
            layerStepperTile(
              title: 'Max chunk size',
              subtitle: 'Жёсткий максимум сервера сейчас 30 записей.',
              value: settings.uploadMaxChunkSize,
              suffix: ' rec',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  uploadMaxChunkSize:
                      clampBetween(settings.uploadMaxChunkSize, -1, 1, 30),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  uploadMaxChunkSize:
                      clampBetween(settings.uploadMaxChunkSize, 1, 1, 30),
                ),
              ),
            ),
          ]),
        ),
      ],
    );
  }
}
