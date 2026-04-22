import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/runtime_store_state.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import '../widgets/permission_center_sheet.dart';
import '../widgets/permission_gate_panel.dart';
import 'app_routes.dart';

class ConnectScreen extends BaseScreen {
  const ConnectScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  ScreenBranch get branch => ScreenBranch.control;

  @override
  String get title => 'Профиль носителя и устройство';

  @override
  String get subtitle =>
      'Здесь заполняется профиль носителя, проверяются разрешения и запускается реальный scan/add flow для часов.';

  @override
  String get kicker => 'устройство';

  @override
  String get step => '1 / 3';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final form = controller.controlForm;
    final binding = controller.activeDevice;
    final hasRuntimeData = controller.hasRuntimeDataFor(binding);
    final permissions = controller.currentFlowPermissions;
    final connectionLabel = controller.activeDeviceConnectionLabel;

    return Column(
      children: <Widget>[
        PermissionGatePanel(
          platformLabel: controller.currentPlatformLabel,
          permissions: permissions,
          onOpenCenter: () => openPermissionCenter(
            context: context,
            controller: controller,
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'данные носителя',
          title: 'Профиль и модель часов',
          body:
              'Заполни реальную модель часов. Если устройство уже подключено, эти поля служат для переподключения и уточнения профиля.',
          child: Column(
            children: <Widget>[
              appTextField(
                label: 'ФИО',
                initialValue: form.fullName,
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(fullName: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Телефон',
                initialValue: form.phone,
                onChanged: (value) =>
                    controller.updateControlForm(form.copyWith(phone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Модель часов',
                initialValue: form.watchModel,
                hint:
                    'Например: HAYLOU RT, Apple Watch, Galaxy Watch. Пустое поле не позволит создать реальное устройство.',
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(watchModel: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              actionButton(
                context: context,
                label: 'Открыть устройства',
                tone: AppActionTone.ghost,
                onPressed: () => onNavigate(AppRoutes.devicesLab),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Экстренный контакт',
                initialValue: form.emergencyContact,
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(emergencyContact: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Телефон контакта',
                initialValue: form.emergencyPhone,
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(emergencyPhone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Комментарий для тревоги',
                initialValue: form.medicalNote,
                maxLines: 4,
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(medicalNote: value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'боевой источник',
          title: 'Как сейчас работает подключение',
          body:
              'Основной продуктовый путь сейчас идёт через реальные Android collectors: L1 system sensor и L2 BLE работают вместе, L3 не показываем как боевой сценарий.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Wrap(
                spacing: AppTokens.space8,
                runSpacing: AppTokens.space8,
                children: <Widget>[
                  statusBadge(
                    label: 'L2 active',
                    tone: AppBadgeTone.online,
                  ),
                  statusBadge(
                    label: 'L1 active',
                    tone: AppBadgeTone.online,
                  ),
                  statusBadge(
                    label: 'L3 hidden',
                    tone: AppBadgeTone.muted,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space12),
              appInfoStrip(
                context: context,
                title: 'Текущий collector',
                body: controller.collectorModeLabel,
                tone: AppPanelTone.soft,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        if (binding == null)
          appPanel(
            context: context,
            tone: AppPanelTone.soft,
            eyebrow: 'статус',
            title: 'Устройство ещё не добавлено',
            body:
                'Список реальных устройств пока пуст. Для product flow это нормальное пустое состояние.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                appInfoStrip(
                  context: context,
                  title: 'Что делать',
                  body:
                      'Укажи модель часов, проверь разрешения и нажми "Подключить устройство". Если хочешь посмотреть список уже добавленных устройств, открой экран устройств.',
                  tone: AppPanelTone.soft,
                ),
                const SizedBox(height: AppTokens.space12),
                actionButton(
                  context: context,
                  label: controller.isDemoModeEnabled
                      ? 'Скрыть demo-данные'
                      : 'Показать demo-данные',
                  onPressed: controller.isDemoModeEnabled
                      ? controller.disableDemoMode
                      : controller.enableDemoMode,
                  tone: AppActionTone.ghost,
                ),
              ],
            ),
          )
        else
          appPanel(
            context: context,
            tone:
                binding.isTestDevice ? AppPanelTone.soft : AppPanelTone.accent,
            eyebrow: 'реальное устройство',
            title: binding.watchModel,
            body: '${binding.adapterLabel} · ${binding.layerLabel}',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                detailRow(label: 'Состояние', value: connectionLabel),
                detailRow(label: 'Статус', value: binding.statusText),
                detailRow(
                  label: 'Firmware',
                  value: binding.firmwareVersion.isEmpty
                      ? 'ещё не получено'
                      : binding.firmwareVersion,
                ),
                detailRow(
                  label: 'BLE / имя',
                  value: binding.bluetoothName.isEmpty
                      ? 'ещё не получено'
                      : binding.bluetoothName,
                ),
                detailRow(
                  label: 'Companion app',
                  value: binding.companionApp.isEmpty
                      ? 'не задан'
                      : binding.companionApp,
                ),
                detailRow(
                  label: 'Добавлено',
                  value: formatRuntimeTimestampLabel(binding.addedAtIso),
                ),
                detailRow(
                  label: 'Последний sync',
                  value: controller.latestSyncedLabel,
                ),
                detailRow(
                  label: 'Измерено',
                  value: controller.latestMeasuredLabel,
                ),
                detailRow(
                  label: 'Получено',
                  value: controller.latestReceivedLabel,
                ),
                if (!hasRuntimeData) ...<Widget>[
                  const SizedBox(height: AppTokens.space12),
                  appInfoStrip(
                    context: context,
                    title: 'Первого живого sync ещё нет',
                    body: controller.staleDataMessage,
                    tone: AppPanelTone.soft,
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'обновление',
          title: 'Как получить свежие данные',
          body:
              'Подсказка завязана на текущий adapter policy и активное устройство. Если устройства ещё нет, показываем общий путь добавления.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              appInfoStrip(
                context: context,
                title: 'Когда данные считаем свежими',
                body: controller.currentFreshnessTarget,
                tone: AppPanelTone.soft,
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Что нажать прямо сейчас',
                body:
                    'Это короткий сценарий на один проход: телефон -> companion app -> часы -> наш refresh.',
                initiallyExpanded: true,
                child: appStepList(
                  items: controller.currentSyncNowSteps,
                  ordered: true,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Если данные всё ещё старые',
                body:
                    'Открывай только когда sync не идёт или на экране висит старый snapshot.',
                initiallyExpanded: false,
                child: appStepList(items: controller.currentTroubleshooting),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: binding == null
              ? 'Открыть окно добавления'
              : 'Открыть устройства и переподключить',
          onPressed: () => onNavigate(AppRoutes.devicesLab),
        ),
        const SizedBox(height: AppTokens.space10),
        actionButton(
          context: context,
          label: 'Открыть список устройств',
          onPressed: () => onNavigate(AppRoutes.devicesLab),
          tone: AppActionTone.secondary,
        ),
        if (binding?.isConnected == true) ...<Widget>[
          const SizedBox(height: AppTokens.space10),
          actionButton(
            context: context,
            label: controller.isSyncingWard
                ? 'Обновляем: ${(controller.wardSyncProgress * 100).round()}%'
                : 'Запросить sync сейчас',
            onPressed: controller.isSyncingWard
                ? null
                : controller.refreshSelectedWard,
            tone: AppActionTone.ghost,
          ),
        ],
      ],
    );
  }

  @override
  ScreenDataMode resolveDataMode(AppController controller) {
    final activeDevice = controller.activeDevice;
    if (activeDevice == null) {
      return controller.isDemoModeEnabled
          ? ScreenDataMode.demo
          : ScreenDataMode.real;
    }
    if (activeDevice.isTestDevice) {
      return controller.isDemoModeEnabled
          ? ScreenDataMode.demo
          : ScreenDataMode.real;
    }
    return ScreenDataMode.real;
  }
}
