import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import 'app_routes.dart';

class ProfileScreen extends BaseScreen {
  const ProfileScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  String get title => 'Профиль носителя и доверенного лица';

  @override
  String get subtitle =>
      'Базовые формы вынесены в общую модель состояния и переживают перезапуск приложения через локальный кэш.';

  @override
  String get kicker => 'profile forms';

  @override
  String get step => 'Профиль';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final control = controller.snapshot.controlForm;
    final trust = controller.snapshot.trustForm;

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          eyebrow: 'носитель',
          title: control.fullName,
          body: '${control.watchModel} · ${control.sourceType}',
          child: Column(
            children: <Widget>[
              appTextField(
                label: 'Телефон носителя',
                initialValue: control.phone,
                onChanged: (value) => controller
                    .updateControlForm(control.copyWith(phone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Экстренный контакт',
                initialValue: control.emergencyContact,
                onChanged: (value) => controller.updateControlForm(
                    control.copyWith(emergencyContact: value)),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'доверенное лицо',
          title: trust.fullName,
          body: '${trust.relationType} · ${trust.channel}',
          child: Column(
            children: <Widget>[
              appTextField(
                label: 'Телефон доверенного лица',
                initialValue: trust.phone,
                onChanged: (value) =>
                    controller.updateTrustForm(trust.copyWith(phone: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appTextField(
                label: 'Email',
                initialValue: trust.email,
                onChanged: (value) =>
                    controller.updateTrustForm(trust.copyWith(email: value)),
              ),
              const SizedBox(height: AppTokens.space12),
              appSelectField(
                label: 'Тип связи',
                value: trust.relationType,
                onChanged: (value) => controller.updateTrustForm(
                    trust.copyWith(relationType: value ?? trust.relationType)),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'parent', child: Text('Родитель')),
                  DropdownMenuItem(value: 'doctor', child: Text('Врач')),
                  DropdownMenuItem(value: 'guardian', child: Text('Опекун')),
                  DropdownMenuItem(
                      value: 'trusted', child: Text('Доверенное лицо')),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: 'Перейти в настройки',
          onPressed: () => onNavigate(AppRoutes.settings),
        ),
      ],
    );
  }
}
