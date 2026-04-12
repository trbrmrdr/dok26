import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/state/app_controller.dart';
import '../base/base_screen.dart';
import '../widgets/app_ui.dart';
import 'app_routes.dart';

class MedicalCardScreen extends BaseScreen {
  const MedicalCardScreen({
    super.key,
    required super.currentRoute,
    required super.onNavigate,
    required super.onBack,
  });

  @override
  ScreenBranch get branch => ScreenBranch.trust;

  @override
  String get title => 'Карточка человека';

  @override
  String get subtitle =>
      'Нужные поля уже заполнены тестовыми данными, а переключатели доступа реально меняют состояние приложения.';

  @override
  String get kicker => 'medical card';

  @override
  String get step => 'Карточка';

  @override
  Widget buildBody(BuildContext context, AppController controller) {
    final ward = controller.selectedWard;

    return Column(
      children: <Widget>[
        appPanel(
          context: context,
          eyebrow: 'медицинский контекст',
          title: ward.name,
          child: Column(
            children: <Widget>[
              detailRow(label: 'Диагноз', value: ward.diagnosis),
              detailRow(label: 'Лекарства', value: ward.medicines),
              detailRow(label: 'Аллергии', value: ward.allergies),
              detailRow(
                  label: 'Доктор',
                  value: '${ward.doctor} · ${ward.doctorPhone}'),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          tone: AppPanelTone.soft,
          eyebrow: 'права доверия',
          title: 'Что сейчас видно доверенному лицу',
          child: Column(
            children: <Widget>[
              appToggleTile(
                label: 'Vitals',
                value: ward.permissions.vitals,
                onChanged: (_) => controller.toggleWardPermission('vitals'),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Location',
                value: ward.permissions.location,
                onChanged: (_) => controller.toggleWardPermission('location'),
              ),
              const SizedBox(height: AppTokens.space12),
              appToggleTile(
                label: 'Alerts',
                value: ward.permissions.alerts,
                onChanged: (_) => controller.toggleWardPermission('alerts'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppTokens.space14),
        appPanel(
          context: context,
          eyebrow: 'экстренная заметка',
          title: 'Что увидит доверенное лицо при тревоге',
          body: ward.emergencyNote,
          child: const SizedBox.shrink(),
        ),
        const SizedBox(height: AppTokens.space14),
        actionButton(
          context: context,
          label: 'Открыть профиль и роли',
          onPressed: () => onNavigate(AppRoutes.profile),
        ),
      ],
    );
  }
}
