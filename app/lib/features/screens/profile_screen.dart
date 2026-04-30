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
    final showPermissionController = permissions.isNotEmpty;

    AppSettings mutateSettings({
      bool? pushEnabled,
      bool? telegramFallback,
      bool? geofenceAlerts,
      bool? weeklyDigest,
      int? latestSyncSeconds,
      bool? gpsEnabled,
      int? gpsIntervalSeconds,
      int? gpsAccuracyTargetM,
      int? gpsRetryPoorAccuracySeconds,
      int? gpsMinDistanceM,
      bool? healthConnectEnabled,
      bool? bleEnabled,
      bool? uploadEnabled,
      int? uploadIntervalSeconds,
      int? uploadMaxChunkSize,
      bool? appUpdateEnabled,
      String? appUpdateMetadataUrl,
      int? appUpdateCheckIntervalSeconds,
      bool? appUpdateAutoDownload,
      bool? appUpdateAutoInstall,
      bool? notifyNewData,
      bool? notifyUploadSuccess,
      bool? notifyManualSyncNeeded,
      bool? notifyAppRestartedDev,
      bool? notifyAppUpdateAvailable,
      bool? notifyAppUpdateProgress,
    }) {
      return settings.copyWith(
        pushEnabled: pushEnabled,
        telegramFallback: telegramFallback,
        geofenceAlerts: geofenceAlerts,
        weeklyDigest: weeklyDigest,
        latestSyncSeconds: latestSyncSeconds,
        gpsEnabled: gpsEnabled,
        gpsIntervalSeconds: gpsIntervalSeconds,
        gpsAccuracyTargetM: gpsAccuracyTargetM,
        gpsRetryPoorAccuracySeconds: gpsRetryPoorAccuracySeconds,
        gpsMinDistanceM: gpsMinDistanceM,
        healthConnectEnabled: healthConnectEnabled,
        bleEnabled: bleEnabled,
        uploadEnabled: uploadEnabled,
        uploadIntervalSeconds: uploadIntervalSeconds,
        uploadMaxChunkSize: uploadMaxChunkSize,
        appUpdateEnabled: appUpdateEnabled,
        appUpdateMetadataUrl: appUpdateMetadataUrl,
        appUpdateCheckIntervalSeconds: appUpdateCheckIntervalSeconds,
        appUpdateAutoDownload: appUpdateAutoDownload,
        appUpdateAutoInstall: appUpdateAutoInstall,
        notifyNewData: notifyNewData,
        notifyUploadSuccess: notifyUploadSuccess,
        notifyManualSyncNeeded: notifyManualSyncNeeded,
        notifyAppRestartedDev: notifyAppRestartedDev,
        notifyAppUpdateAvailable: notifyAppUpdateAvailable,
        notifyAppUpdateProgress: notifyAppUpdateProgress,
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
    final updateState = controller.appUpdateState;
    final awaitingInstall = updateState.awaitingInstallConfirmation;
    final installNotCompleted = updateState.installNotCompleted;
    final needsInstallPermission = updateState.needsInstallPermission;
    final waitingRetry = updateState.waitingForAutoDownloadRetry;
    final configuredApkMetadataUrl = settings.appUpdateMetadataUrl.trim();
    final effectiveApkMetadataUrl = AppEnvironment.effectiveApkMetadataUrl(
      settings.appUpdateMetadataUrl,
    );
    final updateStatusTrailing = updateState.isBusy
        ? '${updateState.downloadProgress}%'
        : awaitingInstall
            ? 'ждёт Android'
            : installNotCompleted
                ? 'не установлено'
                : needsInstallPermission
                    ? 'нужно разрешение'
                    : waitingRetry
                        ? 'ждёт retry'
                        : updateState.updateAvailable
                            ? 'доступно'
                            : 'idle';
    final updateStepMessage = updateState.isBusy
        ? 'Идёт загрузка APK. Оставь приложение открытым; прогресс дублируется в системном уведомлении.'
        : awaitingInstall
            ? 'Системный установщик Android открыт или уже открывался. Нажми Update/Install в системном окне; после возврата приложение сверит versionCode.'
            : installNotCompleted
                ? 'Установка не завершилась. Частые причины: не включено "Разрешить из этого источника", APK подписан другим ключом относительно текущей установки, или установка была отменена.'
                : needsInstallPermission
                    ? 'Android сейчас блокирует установку APK из Watch Guard. Сначала включи разрешение источника, затем повтори установку.'
                    : waitingRetry
                        ? 'Автоповтор временно отложен после ошибки. Ручная кнопка ниже запускает попытку раньше.'
                        : updateState.updateAvailable
                            ? 'Новая сборка найдена. Кнопка ниже скачает APK и откроет системный установщик Android.'
                            : 'Новых Android APK сейчас нет, либо проверка ещё не запускалась.';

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
                      title: 'Notify upload success',
                      value: settings.notifyUploadSuccess,
                      onChanged: (value) => controller.updateSettings(
                        mutateSettings(notifyUploadSuccess: value),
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
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Автообновление APK',
          subtitle:
              'Dev-обновления Android идут через /downloads/android-apk.json. Приложение скачивает APK, проверяет sha256 и открывает системную установку Android.',
          child: layerGroup(<Widget>[
            layerTile(
              title: 'Статус обновления',
              subtitle:
                  'Status: ${valueOrDash(updateState.status)}\nMessage: ${valueOrDash(updateState.message)}\nLast check: ${valueOrDash(controller.formatTimestampLabel(updateState.lastCheckedAtIso))}\nError: ${valueOrDash(updateState.lastError)}',
              trailingWidget: SizedBox(
                width: 118,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      updateStatusTrailing,
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: AppTokens.textSoft,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (updateState.isBusy) ...<Widget>[
                      const SizedBox(height: 8),
                      LinearProgressIndicator(
                        minHeight: 5,
                        value: updateState.downloadProgress <= 0
                            ? null
                            : updateState.downloadProgress / 100,
                        backgroundColor: const Color(0x1F3C6660),
                        color: AppTokens.accent,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            layerTile(
              title: 'Что происходит',
              subtitle: updateStepMessage,
            ),
            layerTile(
              title: 'Опубликованная сборка',
              subtitle:
                  'Version: ${valueOrDash(updateState.latestVersionLabel)}\nFile: ${valueOrDash(updateState.latestFileName)}\nBuilt: ${valueOrDash(updateState.latestBuiltAtLabel)}\nSHA256: ${valueOrDash(updateState.latestSha256)}',
            ),
            layerSwitchTile(
              title: 'Проверять обновления',
              subtitle:
                  'Фоновая проверка metadata с cooldown по интервалу ниже.',
              value: settings.appUpdateEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(appUpdateEnabled: value),
              ),
            ),
            layerSwitchTile(
              title: 'Скачивать автоматически',
              subtitle:
                  'Если найдена версия с большим versionCode, приложение начнёт загрузку APK.',
              value: settings.appUpdateAutoDownload,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(
                  appUpdateAutoDownload: value,
                  appUpdateAutoInstall:
                      value ? settings.appUpdateAutoInstall : false,
                ),
              ),
            ),
            layerSwitchTile(
              title: 'Пытаться установить автоматически',
              subtitle:
                  'После загрузки откроется системный установщик Android. На обычном телефоне подтверждение пользователя всё равно обязательно.',
              value: settings.appUpdateAutoDownload &&
                  settings.appUpdateAutoInstall,
              onChanged: settings.appUpdateAutoDownload
                  ? (value) => controller.updateSettings(
                        mutateSettings(appUpdateAutoInstall: value),
                      )
                  : (_) {},
            ),
            layerSwitchTile(
              title: 'Уведомлять о новой версии',
              value: settings.notifyAppUpdateAvailable,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(notifyAppUpdateAvailable: value),
              ),
            ),
            layerSwitchTile(
              title: 'Уведомлять об ошибках загрузки APK',
              subtitle:
                  'Сам прогресс загрузки всегда показывается отдельным тихим уведомлением.',
              value: settings.notifyAppUpdateProgress,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(notifyAppUpdateProgress: value),
              ),
            ),
            layerTextField(
              label: 'APK metadata URL',
              initialValue: configuredApkMetadataUrl.isEmpty
                  ? effectiveApkMetadataUrl
                  : configuredApkMetadataUrl,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(appUpdateMetadataUrl: value.trim()),
              ),
            ),
            layerTile(
              title: 'Effective metadata URL',
              subtitle: effectiveApkMetadataUrl,
              trailing: configuredApkMetadataUrl.isEmpty ? 'auto' : 'manual',
            ),
            layerStepperTile(
              title: 'Check interval',
              subtitle: 'Как часто фоновый tick может проверять metadata.',
              value: settings.appUpdateCheckIntervalSeconds,
              suffix: ' сек',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  appUpdateCheckIntervalSeconds: clampToMin(
                    settings.appUpdateCheckIntervalSeconds,
                    -30,
                    30,
                  ),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  appUpdateCheckIntervalSeconds:
                      settings.appUpdateCheckIntervalSeconds + 30,
                ),
              ),
            ),
            Wrap(
              spacing: AppTokens.space10,
              runSpacing: AppTokens.space10,
              children: <Widget>[
                layerActionButton(
                  label: 'Проверить обновление',
                  onPressed: () => controller.checkAppUpdate(),
                  tone: LayerButtonTone.outline,
                  expand: false,
                ),
                layerActionButton(
                  label: updateState.isBusy
                      ? 'Остановить загрузку'
                      : awaitingInstall
                          ? 'Открыть установщик ещё раз'
                          : installNotCompleted
                              ? 'Повторить установку'
                              : needsInstallPermission
                                  ? 'Проверить после разрешения'
                                  : waitingRetry
                                      ? 'Повторить вручную'
                                      : 'Скачать и установить',
                  onPressed: updateState.isBusy
                      ? () => controller.cancelAppUpdate()
                      : () => controller.installAppUpdate(),
                  tone: updateState.isBusy
                      ? LayerButtonTone.subtle
                      : LayerButtonTone.filled,
                  expand: false,
                ),
                layerActionButton(
                  label: 'Разрешить установку APK',
                  onPressed: () => controller.openInstallUnknownAppsSettings(),
                  tone: LayerButtonTone.subtle,
                  expand: false,
                ),
              ],
            ),
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Тайминги и точность',
          subtitle:
              'Здесь разнесены три разных цикла: refresh часов/Health Connect, GPS-захват и выгрузка локальной очереди.',
          child: layerGroup(<Widget>[
            layerTile(
              title: 'Watch / Health refresh',
              subtitle:
                  'Проверочный tick идёт каждые 30 сек. Реальный collector запускается, когда данные старше значения ниже; ручная кнопка Sync запускает collector сразу.',
              trailing: '${settings.latestSyncSeconds} сек',
            ),
            layerTile(
              title: 'GPS capture',
              subtitle:
                  'GPS-точки пишутся локально по интервалу ниже; при плохой точности используется отдельный retry.',
              trailing: '${settings.gpsIntervalSeconds} сек',
            ),
            layerTile(
              title: 'Local queue upload',
              subtitle:
                  'Отдельный цикл отправляет накопленные GPS/health/state/log rows на сервер.',
              trailing: '${settings.uploadIntervalSeconds} сек',
            ),
            layerSwitchTile(
              title: 'GPS module',
              subtitle:
                  'Локальный fallback-флаг. Серверный policy может его переопределить.',
              value: settings.gpsEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(gpsEnabled: value),
              ),
            ),
            layerSwitchTile(
              title: 'Health Connect module',
              subtitle:
                  'Включает системный health-layer, если платформа и доступы готовы.',
              value: settings.healthConnectEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(healthConnectEnabled: value),
              ),
            ),
            layerSwitchTile(
              title: 'BLE/watch module',
              subtitle: 'Включает BLE/vendor collectors для активных часов.',
              value: settings.bleEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(bleEnabled: value),
              ),
            ),
            layerStepperTile(
              title: 'Watch refresh stale after',
              subtitle:
                  'Через сколько секунд watch/Health Connect данные считаются устаревшими. Фоновый Health Connect без BLE-часов теперь тоже использует этот интервал.',
              value: settings.latestSyncSeconds,
              suffix: ' сек',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  latestSyncSeconds:
                      clampToMin(settings.latestSyncSeconds, -30, 30),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  latestSyncSeconds: settings.latestSyncSeconds + 30,
                ),
              ),
            ),
            layerStepperTile(
              title: 'GPS interval',
              subtitle: 'Стандартный интервал локального GPS-захвата.',
              value: settings.gpsIntervalSeconds,
              suffix: ' сек',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsIntervalSeconds:
                      clampToMin(settings.gpsIntervalSeconds, -30, 30),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsIntervalSeconds: settings.gpsIntervalSeconds + 30,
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
              value: settings.gpsRetryPoorAccuracySeconds,
              suffix: ' сек',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  gpsRetryPoorAccuracySeconds: clampToMin(
                    settings.gpsRetryPoorAccuracySeconds,
                    -30,
                    30,
                  ),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  gpsRetryPoorAccuracySeconds:
                      settings.gpsRetryPoorAccuracySeconds + 30,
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
          ]),
        ),
        const SizedBox(height: AppTokens.space16),
        layerSection(
          context: context,
          title: 'Серверная отправка',
          subtitle:
              'Локальная очередь выгружается на встроенный сервер. Настройки URL и ключей скрыты из профиля.',
          child: layerGroup(<Widget>[
            layerSwitchTile(
              title: 'Upload enabled',
              subtitle: 'Если выключить, сбор продолжит сохраняться локально.',
              value: settings.uploadEnabled,
              onChanged: (value) => controller.updateSettings(
                mutateSettings(uploadEnabled: value),
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            layerTile(
              title: 'Server status',
              subtitle:
                  'Reachability: ${valueOrDash(serverSync.lastReachabilityStatus)}\nLast check: ${valueOrDash(controller.formatTimestampLabel(serverSync.lastReachabilityAtIso))}',
              trailing: serverSync.serverAvailable ? 'ok' : 'недоступен',
            ),
            layerTile(
              title: 'Device registration',
              subtitle:
                  'Device id: ${valueOrDash(serverSync.serverDeviceId)}\nRegistered: ${valueOrDash(controller.formatTimestampLabel(serverSync.registeredAtIso))}',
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
              subtitle:
                  'Как часто проверять и отправлять локальную очередь на сервер.',
              value: settings.uploadIntervalSeconds,
              suffix: ' сек',
              onDecrease: () => controller.updateSettings(
                mutateSettings(
                  uploadIntervalSeconds:
                      clampToMin(settings.uploadIntervalSeconds, -30, 30),
                ),
              ),
              onIncrease: () => controller.updateSettings(
                mutateSettings(
                  uploadIntervalSeconds: settings.uploadIntervalSeconds + 30,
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
