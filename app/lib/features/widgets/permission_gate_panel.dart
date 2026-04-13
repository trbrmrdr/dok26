import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/device_debug.dart';
import 'app_ui.dart';

class PermissionGatePanel extends StatelessWidget {
  const PermissionGatePanel({
    super.key,
    required this.platformLabel,
    required this.permissions,
    required this.onToggle,
  });

  final String platformLabel;
  final List<DevicePermissionState> permissions;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final blocking = permissions
        .where((item) => item.definition.required && !item.granted)
        .toList();

    return appPanel(
      context: context,
      tone: blocking.isEmpty ? AppPanelTone.soft : AppPanelTone.danger,
      eyebrow: 'доступы',
      title: 'Обязательные доступы · $platformLabel',
      body: blocking.isEmpty
          ? 'Все критичные разрешения сейчас отмечены как выданные. Ниже можно проверить текущее состояние доступов.'
          : 'Есть недостающие доступы. Пока они не выданы, pairing или синхронизация будут заблокированы.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (blocking.isNotEmpty) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppTokens.space14),
              margin: const EdgeInsets.only(bottom: AppTokens.space14),
              decoration: BoxDecoration(
                color: AppTokens.surfaceDanger,
                borderRadius: BorderRadius.circular(AppTokens.radiusLg),
                border: Border.all(color: AppTokens.line),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Text(
                    'Не дано — сделать ничего нельзя',
                    style: TextStyle(
                      color: AppTokens.critical,
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: AppTokens.space8),
                  ...blocking.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: AppTokens.space8),
                      child: Text(
                        '${item.definition.title}: ${item.definition.missingText}',
                        style: const TextStyle(height: 1.45),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ...permissions.map(
            (item) => _PermissionRow(
              state: item,
              onToggle: () => onToggle(item.definition.id),
            ),
          ),
        ],
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.state,
    required this.onToggle,
  });

  final DevicePermissionState state;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.space12),
      padding: const EdgeInsets.all(AppTokens.space14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.74),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppTokens.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth <= AppTokens.breakpointCompact;
          final copy = Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      state.definition.title,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.space12),
                  statusBadge(
                    label: state.granted ? 'дано' : 'нет',
                    tone: state.granted
                        ? AppBadgeTone.online
                        : state.definition.required
                            ? AppBadgeTone.critical
                            : AppBadgeTone.warn,
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.space8),
              Text(
                state.definition.summary,
                style: const TextStyle(
                  color: AppTokens.textSoft,
                  height: 1.45,
                ),
              ),
            ],
          );

          final toggle = Switch.adaptive(
            value: state.granted,
            onChanged: (_) => onToggle(),
            activeColor: AppTokens.accent,
          );

          if (isCompact) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                copy,
                const SizedBox(height: AppTokens.space10),
                toggle,
              ],
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(child: copy),
              const SizedBox(width: AppTokens.space12),
              toggle,
            ],
          );
        },
      ),
    );
  }
}
