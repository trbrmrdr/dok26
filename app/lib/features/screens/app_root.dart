import 'package:flutter/material.dart';

import '../../core/runtime/app_debug_console.dart';
import '../../core/services/app_update_service.dart';
import '../../core/state/app_controller.dart';
import '../../core/state/app_scope.dart';
import '../widgets/permission_center_sheet.dart';
import 'app_routes.dart';
import 'data_screen.dart';
import 'gps_screen.dart';
import 'profile_screen.dart';
import 'watch_screen.dart';

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  String _currentRoute = AppRoutes.profile;
  bool _permissionCenterStateLoaded = false;
  bool _permissionCenterShownOnce = false;
  bool _permissionSheetOpen = false;
  bool _appUpdatePromptOpen = false;
  bool _permissionReminderDismissedForSession = false;
  bool _bootstrappedPermissionCenter = false;
  bool _permissionResumeCheckRunning = false;
  String _lastAppUpdatePromptFingerprint = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshPermissionCenterAfterResume();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // ignore: avoid_print
    print('WG_BOOT app_root: didChangeDependencies');
    if (_bootstrappedPermissionCenter) {
      return;
    }

    _bootstrappedPermissionCenter = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapPermissionCenter();
    });
  }

  void _navigate(String route) {
    final normalized = _normalizeRoute(route);
    if (_currentRoute == normalized) {
      return;
    }
    AppDebugConsole.action(
      'navigate $_currentRoute -> $normalized',
      scope: 'nav',
    );
    setState(() {
      _currentRoute = normalized;
    });
  }

  Future<void> _bootstrapPermissionCenter() async {
    final controller = AppScope.of(context);
    await controller.refreshSystemPermissionState(
      notify: false,
      resolveHealthConnectPermissions: true,
    );
    final shown = await controller.hasShownPermissionCenter();
    if (!mounted) {
      return;
    }

    setState(() {
      _permissionCenterStateLoaded = true;
      _permissionCenterShownOnce = shown;
    });

    if (!shown) {
      await _openPermissionCenter(firstRun: true, autoRequest: true);
      return;
    }

    _permissionReminderDismissedForSession = false;
  }

  Future<void> _refreshPermissionCenterAfterResume() async {
    if (_permissionResumeCheckRunning ||
        _permissionSheetOpen ||
        !_permissionCenterStateLoaded) {
      return;
    }

    _permissionResumeCheckRunning = true;
    try {
      final controller = AppScope.of(context);
      await controller.refreshSystemPermissionState(
        notify: false,
        resolveHealthConnectPermissions: true,
      );
      if (!mounted || _permissionSheetOpen) {
        return;
      }

      if (controller.hasPermissionAttentionItems) {
        setState(() {
          _permissionReminderDismissedForSession = false;
        });
      }
    } finally {
      _permissionResumeCheckRunning = false;
    }
  }

  Future<void> _openPermissionCenter({
    required bool firstRun,
    bool autoRequest = false,
  }) async {
    if (_permissionSheetOpen) {
      return;
    }

    final controller = AppScope.of(context);
    if (controller.currentFlowPermissions.isEmpty) {
      return;
    }
    await controller.refreshSystemPermissionState(
      notify: false,
      resolveHealthConnectPermissions: true,
    );
    if (!mounted) {
      return;
    }
    setState(() {
      _permissionSheetOpen = true;
      _permissionCenterShownOnce = true;
      _permissionReminderDismissedForSession = false;
    });

    await openPermissionCenter(
      context: context,
      controller: controller,
      firstRun: firstRun,
      autoRequest: autoRequest,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _permissionSheetOpen = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    // ignore: avoid_print
    print('WG_BOOT app_root: build route=$_currentRoute');
    final controller = AppScope.of(context);
    _scheduleAppUpdatePrompt(controller);
    final showReminder = _permissionCenterStateLoaded &&
        _permissionCenterShownOnce &&
        controller.hasPermissionAttentionItems &&
        !_permissionSheetOpen &&
        !_permissionReminderDismissedForSession;

    return Stack(
      children: <Widget>[
        _buildScreen(_currentRoute),
        if (showReminder)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: PermissionReminderCard(
                  missingCount: controller.permissionAttentionCount,
                  onOpen: () => _openPermissionCenter(firstRun: false),
                  onDismiss: () {
                    setState(() {
                      _permissionReminderDismissedForSession = true;
                    });
                  },
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _scheduleAppUpdatePrompt(AppController controller) {
    final update = controller.appUpdateState;
    final shouldPrompt =
        update.awaitingInstallConfirmation || update.installNotCompleted;
    if (!shouldPrompt || _permissionSheetOpen || _appUpdatePromptOpen) {
      return;
    }

    final promptKey = _appUpdatePromptKey(update);
    if (promptKey.isEmpty || promptKey == _lastAppUpdatePromptFingerprint) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _permissionSheetOpen || _appUpdatePromptOpen) {
        return;
      }
      final currentUpdate = AppScope.of(context).appUpdateState;
      final stillRelevant = currentUpdate.awaitingInstallConfirmation ||
          currentUpdate.installNotCompleted;
      if (!stillRelevant) {
        return;
      }
      final currentPromptKey = _appUpdatePromptKey(currentUpdate);
      if (currentPromptKey.isEmpty ||
          currentPromptKey == _lastAppUpdatePromptFingerprint) {
        return;
      }
      _openAppUpdatePrompt(currentPromptKey);
    });
  }

  String _appUpdatePromptKey(AppUpdateState update) {
    if (update.latestVersionCode <= 0) {
      return '';
    }
    final fingerprint = update.downloadFingerprint.trim();
    if (fingerprint.isNotEmpty) {
      return '${update.latestVersionCode}:$fingerprint';
    }
    final fileName = update.latestFileName.trim();
    if (fileName.isNotEmpty) {
      return '${update.latestVersionCode}:$fileName';
    }
    return update.latestVersionCode.toString();
  }

  Future<void> _openAppUpdatePrompt(String promptKey) async {
    setState(() {
      _appUpdatePromptOpen = true;
      _lastAppUpdatePromptFingerprint = promptKey;
    });
    final controller = AppScope.of(context);
    final update = controller.appUpdateState;
    final openInstaller = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('APK уже скачан'),
        content: Text(
          update.message.trim().isEmpty
              ? 'Android ждёт подтверждения установки. Можно открыть установщик ещё раз.'
              : update.message,
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Не сейчас'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Обновить'),
          ),
        ],
      ),
    );
    if (openInstaller == true) {
      await controller.installAppUpdate();
    }
    if (!mounted) {
      return;
    }
    setState(() {
      _appUpdatePromptOpen = false;
    });
  }

  Widget _buildScreen(String route) {
    final normalized = _normalizeRoute(route);

    return switch (normalized) {
      AppRoutes.profile => ProfileScreen(
          currentRoute: normalized,
          onNavigate: _navigate,
          onBack: null,
        ),
      AppRoutes.data => DataScreen(
          currentRoute: normalized,
          onNavigate: _navigate,
          onBack: null,
        ),
      AppRoutes.watch => WatchScreen(
          currentRoute: normalized,
          onNavigate: _navigate,
          onBack: null,
        ),
      AppRoutes.gps => GpsScreen(
          currentRoute: normalized,
          onNavigate: _navigate,
          onBack: null,
        ),
      _ => ProfileScreen(
          currentRoute: AppRoutes.profile,
          onNavigate: _navigate,
          onBack: null,
        ),
    };
  }

  String _normalizeRoute(String route) {
    return switch (route) {
      AppRoutes.profile => AppRoutes.profile,
      AppRoutes.data => AppRoutes.data,
      AppRoutes.watch => AppRoutes.watch,
      AppRoutes.gps => AppRoutes.gps,
      _ => AppRoutes.profile,
    };
  }
}
