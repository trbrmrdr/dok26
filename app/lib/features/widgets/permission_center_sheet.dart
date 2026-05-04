import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/design/app_tokens.dart';
import '../../core/models/app_permission.dart';
import '../../core/runtime/runtime_log.dart';
import '../../core/state/app_controller.dart';
import 'app_ui.dart';

Future<void> openPermissionCenter({
  required BuildContext context,
  required AppController controller,
  bool firstRun = false,
  bool autoRequest = false,
}) async {
  if (controller.currentFlowPermissions.isEmpty) {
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
      autoRequest: autoRequest,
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
    final colors = context.appColors;
    final title = missingCount == 1
        ? 'Нужно проверить 1 доступ'
        : 'Нужно проверить $missingCount доступов';

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(AppTokens.space16),
        decoration: BoxDecoration(
          color: colors.surfaceStrong,
          borderRadius: BorderRadius.circular(AppTokens.radiusXl),
          border: Border.all(color: colors.lineStrong),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: colors.panelShadow,
              blurRadius: 28,
              offset: const Offset(0, 12),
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
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: colors.text,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onDismiss,
                  icon: const Icon(Icons.close_rounded),
                  color: colors.textSoft,
                  splashRadius: 18,
                ),
              ],
            ),
            const SizedBox(height: AppTokens.space8),
            Text(
              'Приложение видит, что часть системных доступов отсутствует или выдана частично. Открой центр доступов: он покажет, зачем нужен каждый пункт, и запустит системные окна выдачи.',
              style: TextStyle(
                color: colors.textSoft,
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
    required this.autoRequest,
  });

  final AppController controller;
  final bool firstRun;
  final bool autoRequest;

  @override
  State<_PermissionCenterSheet> createState() => _PermissionCenterSheetState();
}

class _PermissionCenterSheetState extends State<_PermissionCenterSheet>
    with WidgetsBindingObserver {
  String? _busyPermissionId;
  bool _guidedFlowRunning = false;
  bool _autoRequestStarted = false;
  bool _resumeGuidedFlowOnReturn = false;
  bool _resumeAfterSystemReturnRunning = false;
  bool _waitingForSystemReturn = false;
  bool _appIsResumed = true;
  String? _systemSurfacePermissionId;
  final Map<String, int> _guidedAttemptCounts = <String, int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_refreshAndMaybeAutoRequest());
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appIsResumed = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.resumed) {
      unawaited(_resumeGuidedFlowAfterSystemReturn());
    }
  }

  Future<void> _refreshAndMaybeAutoRequest() async {
    await widget.controller.refreshSystemPermissionState(
      resolveHealthConnectPermissions: true,
    );

    if (!mounted || !widget.autoRequest || _autoRequestStarted) {
      return;
    }

    _autoRequestStarted = true;
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) {
      return;
    }
    await _runGuidedFlow(resetAttempts: true);
  }

  Future<AppPermissionActionOutcome?> _runAction(
    AppPermissionState permission, {
    bool partOfGuidedFlow = false,
  }) async {
    if (_busyPermissionId != null) {
      runtimeLog(
        'perm-ui',
        'Action ignored because another permission is busy: current=$_busyPermissionId, requested=${permission.definition.id}.',
      );
      return null;
    }

    setState(() {
      _busyPermissionId = permission.definition.id;
    });

    AppPermissionActionOutcome? outcome;
    try {
      switch (permission.actionIntent) {
        case AppPermissionActionIntent.request:
          outcome = await widget.controller.handlePermissionAction(
            permission.definition.id,
          );
          break;
        case AppPermissionActionIntent.refresh:
          outcome = await widget.controller.handlePermissionAction(
            permission.definition.id,
          );
          break;
        case AppPermissionActionIntent.openAppSettings:
          outcome = await widget.controller.openAppSettings();
          break;
        case AppPermissionActionIntent.openInstallUnknownAppsSettings:
          outcome = await widget.controller.openInstallUnknownAppsSettings();
          break;
        case AppPermissionActionIntent.openLocationSettings:
          outcome = await widget.controller.openLocationSettings();
          break;
        case AppPermissionActionIntent.openBluetoothSettings:
          await widget.controller.openBluetoothSettings();
          outcome = _syntheticExternalOutcome(
            permission,
            'Opened Bluetooth settings.',
          );
          break;
        case AppPermissionActionIntent.openHealthConnectSettings:
          outcome = await widget.controller.openHealthConnectSettings();
          break;
        case AppPermissionActionIntent.openHealthConnectManageAccess:
          outcome = await widget.controller.openHealthConnectManageAccess();
          break;
      }
      if (!partOfGuidedFlow && outcome.openedExternalSurface && mounted) {
        setState(() {
          _waitingForSystemReturn = true;
          _systemSurfacePermissionId = permission.definition.id;
        });
        _resumeGuidedFlowOnReturn = true;
        unawaited(_resumeGuidedFlowAfterDelay());
      }
      return outcome;
    } finally {
      if (mounted) {
        setState(() {
          _busyPermissionId = null;
        });
      }
    }
  }

  AppPermissionActionOutcome _syntheticExternalOutcome(
    AppPermissionState permission,
    String message,
  ) {
    final remaining = _guidedPermissions(
      widget.controller.currentFlowPermissions,
    );
    final outcome = AppPermissionActionOutcome(
      permissionId: permission.definition.id,
      status: AppPermissionActionOutcomeStatus.openedSettings,
      message: message,
      openedExternalSurface: true,
      changed: false,
      beforeGranted: permission.granted,
      afterGranted: permission.granted,
      remainingPermissionIds:
          remaining.map((item) => item.definition.id).toList(growable: false),
      remainingPermissionTitles: remaining
          .map((item) => item.definition.title)
          .toList(growable: false),
    );
    runtimeLog(
      'perm-ui',
      'Synthetic external outcome: permission=${outcome.permissionId}, remaining=${outcome.remainingPermissionIds.join(', ')}.',
    );
    return outcome;
  }

  Future<void> _runGuidedFlow({required bool resetAttempts}) async {
    if (_guidedFlowRunning || _busyPermissionId != null) {
      runtimeLog(
        'perm-ui',
        'Guided flow ignored: running=$_guidedFlowRunning, busy=$_busyPermissionId.',
      );
      return;
    }

    if (resetAttempts) {
      _guidedAttemptCounts.clear();
    }

    setState(() {
      _guidedFlowRunning = true;
    });

    try {
      runtimeLog(
        'perm-ui',
        'Guided flow started: resetAttempts=$resetAttempts.',
      );
      while (mounted) {
        final next = _firstPendingGuidedPermission(
          widget.controller.currentFlowPermissions,
          _guidedAttemptCounts,
        );
        if (next == null) {
          final remaining = _guidedPermissions(
            widget.controller.currentFlowPermissions,
          );
          if (remaining.isNotEmpty) {
            runtimeLog(
              'perm-ui',
              'Guided flow completed one pass. Waiting for user retry or system return. remaining=${remaining.map((item) => item.definition.id).join(', ')}.',
            );
          }
          runtimeLog(
            'perm-ui',
            'Guided flow has no next step. remaining=${remaining.map((item) => item.definition.id).join(', ')}.',
          );
          break;
        }

        final leavesApp = _requiresSystemSurfaceStep(next);
        if (leavesApp) {
          final shouldOpen = await _showSystemSurfaceStepDialog(next);
          if (!shouldOpen || !mounted) {
            break;
          }
          setState(() {
            _waitingForSystemReturn = true;
            _systemSurfacePermissionId = next.definition.id;
          });
        }

        _guidedAttemptCounts[next.definition.id] =
            (_guidedAttemptCounts[next.definition.id] ?? 0) + 1;
        final outcome = await _runAction(next, partOfGuidedFlow: true);
        await widget.controller.refreshSystemPermissionState(
          resolveHealthConnectPermissions: true,
        );

        if (leavesApp) {
          final openedExternal = outcome?.openedExternalSurface ?? false;
          if (openedExternal) {
            _resumeGuidedFlowOnReturn = true;
            unawaited(_resumeGuidedFlowAfterDelay());
          } else {
            runtimeLog(
              'perm-ui',
              'Expected external surface did not open for ${next.definition.id}; continuing guided flow in-app.',
            );
            if (mounted) {
              setState(() {
                _waitingForSystemReturn = false;
                _systemSurfacePermissionId = null;
              });
            }
            await Future<void>.delayed(const Duration(milliseconds: 350));
            continue;
          }
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 350));
        break;
      }
    } finally {
      if (mounted) {
        setState(() {
          _guidedFlowRunning = false;
        });
      }
    }
  }

  Future<void> _resumeGuidedFlowAfterDelay() async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    await _resumeGuidedFlowAfterSystemReturn();
  }

  Future<void> _resumeGuidedFlowAfterSystemReturn() async {
    if (!mounted ||
        !_appIsResumed ||
        !_resumeGuidedFlowOnReturn ||
        _guidedFlowRunning ||
        _resumeAfterSystemReturnRunning) {
      return;
    }

    _resumeAfterSystemReturnRunning = true;
    try {
      await Future<void>.delayed(
        _systemReturnRefreshDelay(_systemSurfacePermissionId),
      );
      if (!mounted) {
        return;
      }

      await widget.controller.refreshSystemPermissionState(
        resolveHealthConnectPermissions: true,
      );
      if (!mounted) {
        return;
      }

      final remaining = _guidedPermissions(
        widget.controller.currentFlowPermissions,
      );
      runtimeLog(
        'perm-ui',
        'Returned from system surface: remaining=${remaining.map((item) => item.definition.id).join(', ')}.',
      );

      setState(() {
        _waitingForSystemReturn = false;
        _systemSurfacePermissionId = null;
      });

      _resumeGuidedFlowOnReturn = false;
    } finally {
      _resumeAfterSystemReturnRunning = false;
    }
  }

  Duration _systemReturnRefreshDelay(String? permissionId) {
    return switch (permissionId) {
      'android.apk_install' => const Duration(milliseconds: 900),
      'android.health_connect' => const Duration(milliseconds: 700),
      _ => const Duration(milliseconds: 450),
    };
  }

  AppPermissionState? _firstPendingGuidedPermission(
    List<AppPermissionState> permissions,
    Map<String, int> attemptCounts,
  ) {
    for (final permission in _guidedPermissions(permissions)) {
      final attemptCount = attemptCounts[permission.definition.id] ?? 0;
      if (attemptCount == 0) {
        return permission;
      }
    }
    return null;
  }

  List<AppPermissionState> _guidedPermissions(
    List<AppPermissionState> permissions,
  ) {
    return permissions.where(_needsGuidedAction).toList()
      ..sort(
        (left, right) =>
            _guidedPriority(left.definition.id) -
            _guidedPriority(right.definition.id),
      );
  }

  int _guidedPriority(String permissionId) {
    return switch (permissionId) {
      'android.notifications' => 10,
      'android.bluetooth' => 20,
      'android.location' => 30,
      'android.health_connect' => 40,
      'android.apk_install' => 85,
      'android.background_location' => 90,
      'web.notifications' => 10,
      'web.location' => 20,
      _ => 100,
    };
  }

  bool _needsGuidedAction(AppPermissionState permission) {
    final permissionId = permission.definition.id;
    if (permissionId.startsWith('web.')) {
      return !permission.granted &&
          permission.status != AppPermissionStatus.blocked;
    }
    if (permissionId == 'android.health_connect') {
      if (widget.controller.healthConnectManualPermissionMode ||
          !widget.controller.healthConnectPermissionRequestAvailable) {
        return false;
      }
      return !permission.granted ||
          widget.controller.missingHealthConnectPermissions.isNotEmpty;
    }
    if (permissionId == 'android.background_location') {
      return !permission.granted;
    }
    if (permissionId == 'android.apk_install') {
      return widget.controller.settings.appUpdateAutoInstall &&
          !permission.granted;
    }
    return permission.isBlocking;
  }

  bool _opensExternalSurface(AppPermissionActionIntent intent) {
    return intent == AppPermissionActionIntent.openAppSettings ||
        intent == AppPermissionActionIntent.openInstallUnknownAppsSettings ||
        intent == AppPermissionActionIntent.openLocationSettings ||
        intent == AppPermissionActionIntent.openBluetoothSettings ||
        intent == AppPermissionActionIntent.openHealthConnectSettings ||
        intent == AppPermissionActionIntent.openHealthConnectManageAccess;
  }

  bool _requiresSystemSurfaceStep(AppPermissionState permission) {
    return _opensExternalSurface(permission.actionIntent) ||
        permission.definition.id == 'android.background_location';
  }

  Future<bool> _showSystemSurfaceStepDialog(
    AppPermissionState permission,
  ) async {
    final instruction = _systemSurfaceInstruction(permission);
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title: Text(
                'Сейчас откроются настройки: ${permission.definition.title}'),
            content: Text(instruction),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Не сейчас'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogContext).pop(true),
                child: const Text('Открыть настройки'),
              ),
            ],
          ),
        ) ??
        false;
  }

  String _systemSurfaceInstruction(AppPermissionState permission) {
    return switch (permission.definition.id) {
      'android.background_location' =>
        'Android не даёт фоновую геолокацию обычным всплывающим окном. Мы откроем настройки приложения. Там выбери "Разрешения" -> "Геопозиция" -> "Разрешать всегда", затем вернись назад в приложение.',
      'android.location' =>
        'Мы откроем системные настройки геолокации. Включи службу геопозиции или верни разрешение приложению, затем вернись назад.',
      'android.bluetooth' =>
        'Мы откроем настройки Bluetooth. Включи Bluetooth, затем вернись назад в приложение.',
      'android.health_connect' =>
        'Мы откроем Health Connect. Заверши onboarding, обновление или Manage access, если Android просит это сделать. После возврата приложение проверит права.',
      'android.apk_install' =>
        'Мы откроем настройки установки неизвестных приложений для Watch Guard. Включи "Разрешить из этого источника", если хочешь dev-автообновления APK, затем вернись назад.',
      _ =>
        'Мы откроем системный экран для этого доступа. Включи нужный пункт и вернись назад в приложение.',
    };
  }

  String _systemSurfacePermissionTitle(List<AppPermissionState> permissions) {
    final permissionId = _systemSurfacePermissionId;
    if (permissionId == null) {
      return 'системного доступа';
    }
    for (final permission in permissions) {
      if (permission.definition.id == permissionId) {
        return permission.definition.title;
      }
    }
    return 'системного доступа';
  }

  Future<void> _handleContinue(List<AppPermissionState> attention) async {
    if (attention.isEmpty) {
      await Navigator.of(context).maybePop();
      return;
    }

    final shouldClose = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Доступы ещё не готовы'),
            content: Text(
              'Эти пункты всё ещё требуют внимания:\n\n${attention.map((item) => '- ${item.definition.title}').join('\n')}\n\nЕсли Android открыл настройки, вернись сюда после ручного включения доступа.',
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
        final colors = context.appColors;
        final permissions = widget.controller.currentFlowPermissions;
        final attention = _guidedPermissions(permissions);
        final webFlow = permissions.isNotEmpty &&
            permissions.every((item) => item.definition.id.startsWith('web.'));

        return FractionallySizedBox(
          heightFactor: 0.92,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.device,
              borderRadius: const BorderRadius.vertical(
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
                      color: colors.lineStrong,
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
                                ? 'Сейчас приложение объяснит, зачем нужны системные права. Автоматически будет запрошен только следующий доступ; остальные запускаются вручную.'
                                : 'Некоторые доступы отсутствуют или выданы частично. Пока они не включены, сбор GPS, Health Connect, watch SDK или уведомления могут работать неполно.',
                            style:
                                Theme.of(context).textTheme.bodyLarge?.copyWith(
                                      color: colors.textSoft,
                                      height: 1.5,
                                    ),
                          ),
                          const SizedBox(height: AppTokens.space14),
                          _PermissionIntroCard(
                            autoRequest: widget.autoRequest,
                            attentionCount: attention.length,
                            running: _guidedFlowRunning,
                            webFlow: webFlow,
                            onStart: attention.isEmpty
                                ? null
                                : () => unawaited(
                                      _runGuidedFlow(resetAttempts: true),
                                    ),
                          ),
                          if (_waitingForSystemReturn) ...<Widget>[
                            const SizedBox(height: AppTokens.space12),
                            _SystemReturnCard(
                              permissionTitle:
                                  _systemSurfacePermissionTitle(permissions),
                            ),
                          ],
                          const SizedBox(height: AppTokens.space16),
                          Wrap(
                            spacing: AppTokens.space8,
                            runSpacing: AppTokens.space8,
                            children: <Widget>[
                              statusBadge(
                                label: attention.isEmpty
                                    ? 'доступы готовы'
                                    : '${attention.length} нужно выдать',
                                tone: attention.isEmpty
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
                            label: attention.isEmpty
                                ? 'Продолжить'
                                : 'Продолжить без доступов',
                            tone: AppActionTone.secondary,
                            onPressed: () => _handleContinue(attention),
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

class _PermissionIntroCard extends StatelessWidget {
  const _PermissionIntroCard({
    required this.autoRequest,
    required this.attentionCount,
    required this.running,
    required this.webFlow,
    required this.onStart,
  });

  final bool autoRequest;
  final int attentionCount;
  final bool running;
  final bool webFlow;
  final VoidCallback? onStart;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final title = attentionCount == 0
        ? 'Все нужные доступы уже выглядят готовыми'
        : 'Нужно пройти $attentionCount системных шагов';
    final buttonLabel = running
        ? 'Открываю системный запрос...'
        : attentionCount == 0
            ? 'Доступы готовы'
            : autoRequest
                ? 'Запустить следующий запрос'
                : 'Выдать следующий доступ';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space16),
      decoration: BoxDecoration(
        color: colors.trustSoft,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        border: Border.all(color: colors.lineStrong),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              color: colors.text,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: AppTokens.space10),
          if (webFlow) ...const <Widget>[
            _PermissionIntroLine(
              title: 'Геопозиция браузера',
              text:
                  'Можно запросить только foreground-доступ через browser prompt. Фоновой геолокации и Android-настроек в web-версии нет.',
            ),
            _PermissionIntroLine(
              title: 'Уведомления браузера',
              text:
                  'Показываем только если браузер поддерживает Notification API. Health Connect, watch SDK и background location здесь не запрашиваются.',
            ),
          ] else ...const <Widget>[
            _PermissionIntroLine(
              title: 'Health Connect',
              text:
                  'Разреши чтение Heart Rate, Oxygen Saturation и Steps. Если Android дал только часть пунктов, приложение покажет, чего не хватает.',
            ),
            _PermissionIntroLine(
              title: 'Геолокация',
              text:
                  'Для работы после сворачивания нужен режим "Разрешать всегда". На Android 11+ этот пункт часто включается только через настройки приложения.',
            ),
            _PermissionIntroLine(
              title: 'Уведомления и Bluetooth',
              text:
                  'Уведомления нужны для тревог и статусов, Bluetooth нужен только тем SDK-источникам, которые используют системное соединение с часами.',
            ),
          ],
          const SizedBox(height: AppTokens.space8),
          Text(
            autoRequest
                ? 'Сейчас запустится только ближайший системный запрос. После возврата следующий пункт можно запустить кнопкой.'
                : 'Нажми кнопку ниже, чтобы выдать следующий доступ. Если Android откроет настройки, включи доступ вручную и вернись в приложение.',
            style: TextStyle(
              color: colors.textSoft,
              height: 1.45,
            ),
          ),
          const SizedBox(height: AppTokens.space14),
          actionButton(
            context: context,
            label: buttonLabel,
            onPressed: running || attentionCount == 0 ? null : onStart,
          ),
        ],
      ),
    );
  }
}

class _PermissionIntroLine extends StatelessWidget {
  const _PermissionIntroLine({
    required this.title,
    required this.text,
  });

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.space8),
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            color: colors.text,
            height: 1.45,
            fontSize: 14,
          ),
          children: <TextSpan>[
            TextSpan(
              text: '$title: ',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            TextSpan(text: text),
          ],
        ),
      ),
    );
  }
}

class _SystemReturnCard extends StatelessWidget {
  const _SystemReturnCard({
    required this.permissionTitle,
  });

  final String permissionTitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppTokens.space14),
      decoration: BoxDecoration(
        color: colors.warningSoft,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: colors.warning.withOpacity(0.42)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(
              Icons.settings_rounded,
              size: 20,
              color: colors.warning,
            ),
          ),
          const SizedBox(width: AppTokens.space10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Ждём возврата из настроек: $permissionTitle',
                  style: TextStyle(
                    color: colors.text,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Включи нужный пункт в системном окне и вернись назад. Приложение обновит список, следующий доступ запускается вручную.',
                  style: TextStyle(
                    color: colors.textSoft,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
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
    final colors = context.appColors;
    final badgeTone = switch (permission.status) {
      AppPermissionStatus.granted => AppBadgeTone.online,
      AppPermissionStatus.partial => AppBadgeTone.warn,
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
        color: colors.fieldFill,
        borderRadius: BorderRadius.circular(AppTokens.radiusLg),
        border: Border.all(color: colors.line),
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
                  activeColor: colors.accent,
                ),
                const SizedBox(width: AppTokens.space8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final title = Text(
                            permission.definition.title,
                            style: TextStyle(
                              color: colors.text,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                            ),
                          );
                          final badge = statusBadge(
                            label: permission.statusLabel,
                            tone: badgeTone,
                          );
                          if (constraints.maxWidth < 260) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                title,
                                const SizedBox(height: AppTokens.space8),
                                badge,
                              ],
                            );
                          }
                          return Row(
                            children: <Widget>[
                              Expanded(child: title),
                              const SizedBox(width: AppTokens.space8),
                              Flexible(
                                flex: 0,
                                child: badge,
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        permission.definition.summary,
                        style: TextStyle(
                          color: colors.textSoft,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: AppTokens.space8),
                      Text(
                        permission.statusNote,
                        style: TextStyle(
                          color: colors.text,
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
                  foregroundColor: colors.text,
                  side: BorderSide(color: colors.lineStrong),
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
