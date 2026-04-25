import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/app_permission.dart';
import '../../core/state/app_controller.dart';
import 'app_ui.dart';

Future<void> openPermissionCenter({
  required BuildContext context,
  required AppController controller,
  bool firstRun = false,
}) async {
  if (kIsWeb || controller.isViewerOnlyMode) {
    return;
  }

  await controller.markPermissionCenterShown();
  if (!context.mounted) {
    return;
  }

  await showModalBottomSheet<void>(
    context: context,
    isDismissible: !firstRun,
    enableDrag: !firstRun,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PermissionCenterSheet(
      controller: controller,
      firstRun: firstRun,
    ),
  );
}

class PermissionReminderCard extends StatelessWidget {
  const PermissionReminderCard({
    super.key,
    required this.missingCount,
    required this.onOpen,
    required this.onDismiss,
  });

  final int missingCount;
  final VoidCallback onOpen;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final title = missingCount == 1
        ? 'Не выдан 1 обязательный доступ'
        : 'Не выдано $missingCount обязательных доступов';

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space16),
        decoration: BoxDecoration(
          color: const Color(0xF8FFF8F3),
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          border: Border.all(color: AppTokens.lineStrong),
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x182F2923),
              blurRadius: 28,
              offset: Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: AppTokens.text,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded),
                  color: AppTokens.textSoft,
                  splashRadius: 18,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space8),
            const Text(
              'Без этих обязательных доступов приложение не сможет нормально работать: не поднимутся GPS, BLE, уведомления и системный health-layer.',
              style: TextStyle(
                color: AppTokens.textSoft,
                height: 1.45,
              ),
            ),
            const SizedBox(height: AppTokens.space12),
            actionButton(
              context: context,
              label: 'Открыть центр доступов',
              onPressed: onOpen,
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionCenterSheet extends StatefulWidget {
  const _PermissionCenterSheet({
    required this.controller,
    required this.firstRun,
  });

  final AppController controller;
  final bool firstRun;

  @override
  State<_PermissionCenterSheet> createState() => _PermissionCenterSheetState();
}

class _PermissionCenterSheetState extends State<_PermissionCenterSheet> {
  String? _busyPermissionId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(
        widget.controller.refreshSystemPermissionState(
          resolveHealthConnectPermissions: true,
        ),
      );
    });
  }

  Future<void> _runAction(AppPermissionState permission) async {
    if (_busyPermissionId != null) {
      return;
    }

    setState(() {
      _busyPermissionId = permission.definition.id;
    });

    try {
      switch (permission.actionIntent) {
        case AppPermissionActionIntent.request:
          await widget.controller
              .handlePermissionAction(permission.definition.id);
          break;
        case AppPermissionActionIntent.refresh:
          await widget.controller.refreshSystemPermissionState(
            resolveHealthConnectPermissions: true,
          );
          break;
        case AppPermissionActionIntent.openAppSettings:
          await widget.controller.openAppSettings();
          break;
        case AppPermissionActionIntent.openLocationSettings:
          await widget.controller.openLocationSettings();
          break;
        case AppPermissionActionIntent.openBluetoothSettings:
          await widget.controller.openBluetoothSettings();
          break;
        case AppPermissionActionIntent.openHealthConnectSettings:
          await widget.controller.openHealthConnectSettings();
          break;
        case AppPermissionActionIntent.openHealthConnectManageAccess:
          await widget.controller.openHealthConnectManageAccess();
          break;
      }
    } finally {
      if (mounted) {
        setState(() {
          _busyPermissionId = null;
        });
      }
    }
  }

  Future<void> _handleContinue(List<AppPermissionState> blocking) async {
    if (blocking.isEmpty) {
      await Navigator.of(context).maybePop();
      return;
    }

    final shouldClose = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Нужны обязательные доступы'),
            content: Text(
              'Без этих разрешений приложение не сможет корректно работать:\n\n${blocking.map((item) => '- ${item.definition.title}').join('\n')}',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Вернуться'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Закрыть всё равно'),
              ),
            ],
          ),
        ) ??
        false;

    if (shouldClose && mounted) {
      await Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final permissions = widget.controller.currentFlowPermissions;
        final blocking = permissions.where((item) => item.isBlocking).toList();

        return FractionallySizedBox(
          heightFactor: 0.92,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: AppTokens.device,
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(AppTokens.radius2xl),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                children: <Widget>[
                  const SizedBox(height: AppTokens.space12),
                  Container(
                    width: 48,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppTokens.lineStrong,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(
                        AppTokens.space18,
                        AppTokens.space18,
                        AppTokens.space18,
                        AppTokens.space18,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            widget.firstRun
                                ? 'Центр доступов'
                                : 'Проверь доступы ещё раз',
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                          const SizedBox(height: AppTokens.space12),
                          Text(
                            widget.firstRun
                                ? 'Сначала приложение уже открылось, и только теперь мы безопасно проверяем системные права. Ниже перечислены все Android-доступы, без которых приложение не сможет корректно работать.'
                                : 'Здесь показаны все системные доступы. Если обязательные права не выданы, приложение не сможет нормально работать, пока ты не включишь их в системных окнах или настройках.',
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: AppTokens.textSoft,
                                      height: 1.5,
                                    ),
                          ),
                          const SizedBox(height: AppTokens.space14),
                          Wrap(
                            spacing: AppTokens.space8,
                            runSpacing: AppTokens.space8,
                            children: <Widget>[
                              statusBadge(
                                label: blocking.isEmpty
                                    ? 'всё обязательное дано'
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
                          const SizedBox(height: AppTokens.space16),
                          ...permissions.map(
                            (permission) => _PermissionCenterRow(
                              permission: permission,
                              busy:
                                  _busyPermissionId == permission.definition.id,
                              onPressed: () => _runAction(permission),
                            ),
                          ),
                          const SizedBox(height: AppTokens.space8),
                          actionButton(
                            context: context,
                            label: blocking.isEmpty
                                ? 'Продолжить'
                                : 'Продолжить без доступов',
                            tone: AppActionTone.secondary,
                            onPressed: () => _handleContinue(blocking),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _PermissionCenterRow extends StatelessWidget {
  const _PermissionCenterRow({
    required this.permission,
    required this.busy,
    required this.onPressed,
  });

  final AppPermissionState permission;
  final bool busy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final badgeTone = switch (permission.status) {
      AppPermissionStatus.granted => AppBadgeTone.online,
      AppPermissionStatus.requestable => permission.definition.required
          ? AppBadgeTone.critical
          : AppBadgeTone.warn,
      AppPermissionStatus.needsSettings => AppBadgeTone.warn,
      AppPermissionStatus.serviceDisabled => AppBadgeTone.warn,
      AppPermissionStatus.blocked => AppBadgeTone.warn,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: AppTokens.space12),
      padding: const EdgeInsets.all(AppTokens.space16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.76),
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: AppTokens.line),
      ),
      child: InkWell(
        onTap: busy ? null : onPressed,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Checkbox.adaptive(
                  value: permission.granted,
                  onChanged: busy ? null : (_) => onPressed(),
                  activeColor: AppTokens.accent,
                ),
                const SizedBox(width: AppTokens.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              permission.definition.title,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppTokens.space8),
                          statusBadge(
                            label: permission.statusLabel,
                            tone: badgeTone,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        permission.definition.summary,
                        style: const TextStyle(
                          color: AppTokens.textSoft,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        permission.statusNote,
                        style: const TextStyle(
                          color: AppTokens.text,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: busy ? null : onPressed,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppTokens.text,
                  side: const BorderSide(color: AppTokens.lineStrong),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppTokens.radiusMd),
                  ),
                ),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(permission.actionLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
