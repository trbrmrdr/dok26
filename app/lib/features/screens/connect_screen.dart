import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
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
      'Все главные поля уже лежат в локальном state и кэше. Тут же выбирается активный слой подключения и стартует pairing.';

  @override
  String get kicker => 'устройство';

  @override
  String get step => '1 / 3';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final form = controller.snapshot.controlForm;
    final selectedAdapter = controller.snapshot.selectedAdapterId;
    final binding = controller.deviceBinding;
    final selectedWatch = controller.selectedDebugWatch;
    final permissions = controller.permissionsForWatch(selectedWatch);

    return Column(
      children: <Widget>[
        PermissionGatePanel(
          platformLabel: controller.activeDebugPlatformLabel,
          permissions: permissions,
          onToggle: controller.togglePermissionGrant,
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'данные носителя',
          title: 'Профиль и модель часов',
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
                hint: 'Например: HAYLOU RT, Apple Watch, Galaxy Watch.',
                onChanged: (value) => controller
                    .updateControlForm(form.copyWith(watchModel: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              actionButton(
                context: context,
                label: 'Выбрать из device lab',
                tone: AppActionTone.ghost,
                onPressed: () => onNavigate(AppRoutes.devicesLab),
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Источник данных',
                value: form.sourceType,
                onChanged: (value) => controller.updateControlForm(
                    form.copyWith(sourceType: value ?? form.sourceType)),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(
                      value: 'health_layer', child: Text('Health layer')),
                  DropdownMenuItem(
                      value: 'vendor_sdk', child: Text('Vendor SDK / BLE')),
                  DropdownMenuItem(
                      value: 'internal_app',
                      child: Text('Internal app bridge')),
                ],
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
          eyebrow: 'слои подключения',
          title: 'Выбор активного коннектора',
          body:
              'Третий слой остаётся research-only и не считается основным для production render path.',
          child: Column(
            children: controller.adapters.map((adapter) {
              final active = adapter.id == selectedAdapter;
              return Padding(
                padding: const EdgeInsets.only(bottom: AppTokens.space12),
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                  child: InkWell(
                    onTap: () => controller.selectAdapter(adapter.id),
                    borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(AppTokens.space16),
                      decoration: BoxDecoration(
                        color: active
                            ? const Color(0x1F3C6660)
                            : Colors.white.withOpacity(0.72),
                        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                        border: Border.all(
                            color: active ? AppTokens.accent : AppTokens.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  adapter.label,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppTokens.space12),
                              statusBadge(
                                label: adapter.debugOnly ? 'research' : 'ready',
                                tone: adapter.debugOnly
                                    ? AppBadgeTone.muted
                                    : AppBadgeTone.online,
                              ),
                            ],
                          ),
                          const SizedBox(height: AppTokens.space8),
                          Text(
                            adapter.description,
                            style: const TextStyle(
                                color: AppTokens.textSoft, height: 1.45),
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
        if (binding != null) ...<Widget>[
          const SizedBox(height: AppTokens.space14),
          appPanel(
            context: context,
            tone: AppPanelTone.accent,
            eyebrow: 'подключено',
            title: binding.watchModel,
            body: '${binding.adapterLabel} · ${binding.layerLabel}',
            child: Text(
              '${binding.statusText}\nFirmware: ${binding.firmwareVersion}\nBattery: ${binding.batteryPct}%',
              style: const TextStyle(height: 1.5),
            ),
          ),
        ],
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'обновление',
          title: 'Как получить свежие данные',
          body:
              'Короткая подсказка прямо на экране подключения: что делать, если на часах новые данные есть, а в приложении они ещё старые.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              appInfoStrip(
                context: context,
                title: 'Когда данные считаем свежими',
                body: selectedWatch.freshnessTarget,
                tone: AppPanelTone.soft,
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Что нажать прямо сейчас',
                body:
                    'Это короткий сценарий на один проход: телефон -> companion app -> часы -> наш refresh.',
                initiallyExpanded: true,
                child: appStepList(
                  items: selectedWatch.syncNowSteps,
                  ordered: true,
                ),
              ),
              const SizedBox(height: AppTokens.space12),
              AppDisclosurePanel(
                title: 'Если данные всё ещё старые',
                body:
                    'Открывай только когда sync не идёт или на экране висит старый snapshot.',
                initiallyExpanded: false,
                child: appStepList(items: selectedWatch.troubleshooting),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: binding?.isConnected == true
              ? 'Переподключить устройство'
              : 'Подключить устройство',
          onPressed: () {
            if (controller.snapshot.selectedDebugWatchId != selectedWatch.id) {
              controller.applyDebugWatch(selectedWatch.id);
            }
            controller.connectSelectedAdapter();
          },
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
}
