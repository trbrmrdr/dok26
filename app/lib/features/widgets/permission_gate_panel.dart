import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/app_permission.dart';
import 'app_ui.dart';

class PermissionGatePanel extends StatelessWidget {
  const PermissionGatePanel({
    super.key,
    required this.platformLabel,
    required this.permissions,
    required this.onOpenCenter,
  });

  final String platformLabel;
  final List<AppPermissionState> permissions;
  final VoidCallback onOpenCenter;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final blocking = permissions.where((item) => item.isBlocking).toList();

    return appPanel(
      context: context,
      tone: blocking.isEmpty ? AppPanelTone.soft : AppPanelTone.danger,
      eyebrow: 'доступы',
      title: 'Обязательные доступы · $platformLabel',
      body: blocking.isEmpty
          ? 'Все критичные разрешения отмечены как выданные. Полный список и повторный запрос лежат в отдельном центре доступов.'
          : 'Есть недостающие доступы. Приложение не блокируем, но GPS, pairing или sync будут неполными, пока эти права не выданы.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (blocking.isNotEmpty) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTokens.space14),
              margin: const EdgeInsets.only(bottom: AppTokens.space14),
              decoration: BoxDecoration(
                color: colors.surfaceDanger,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: colors.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Сейчас требуют внимания',
                    style: TextStyle(
                      color: colors.critical,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  ...blocking.take(3).map(
                        (item) => Padding(
                          padding:
                              const EdgeInsets.only(bottom: AppTokens.space8),
                          child: Text(
                            '${item.definition.title}: ${item.statusNote}',
                            style: const TextStyle(height: 1.45),
                          ),
                        ),
                      ),
                  if (blocking.length > 3)
                    Text(
                      'И ещё ${blocking.length - 3} пунктов лежат в полном центре доступов.',
                      style: TextStyle(
                        color: colors.textSoft,
                        height: 1.45,
                      ),
                    ),
                ],
              ),
            ),
          ],
          Wrap(
            spacing: AppTokens.space8,
            runSpacing: AppTokens.space8,
            children: <Widget>[
              statusBadge(
                label: blocking.isEmpty
                    ? 'обязательное ок'
                    : '${blocking.length} missing',
                tone: blocking.isEmpty
                    ? AppBadgeTone.online
                    : AppBadgeTone.critical,
              ),
              statusBadge(
                label: '${permissions.length} проверок',
                tone: AppBadgeTone.muted,
              ),
            ],
          ),
          const SizedBox(height: AppTokens.space12),
          actionButton(
            context: context,
            label: 'Открыть центр доступов',
            onPressed: onOpenCenter,
          ),
        ],
      ),
    );
  }
}
