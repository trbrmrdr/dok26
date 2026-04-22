import 'package:flutter/material.dart';

import '../../core/state/app_scope.dart';
import '../widgets/permission_center_sheet.dart';
import 'app_routes.dart';
import 'connect_screen.dart';
import 'devices_lab_screen.dart';
import 'home_screen.dart';
import 'medical_card_screen.dart';
import 'monitor_screen.dart';
import 'profile_screen.dart';
import 'settings_screen.dart';
import 'wards_screen.dart';

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> {
  final List<String> _stack = <String>[AppRoutes.home];
  bool _permissionCenterStateLoaded = false;
  bool _permissionCenterShownOnce = false;
  bool _permissionSheetOpen = false;
  bool _permissionReminderDismissedForSession = false;
  bool _skipReminderThisSession = false;
  bool _bootstrappedPermissionCenter = false;

  String get _currentRoute => _stack.isEmpty ? AppRoutes.home : _stack.last;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrappedPermissionCenter) {
      return;
    }

    _bootstrappedPermissionCenter = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapPermissionCenter();
    });
  }

  void _navigate(String route) {
    if (_currentRoute == route) {
      return;
    }
    setState(() {
      _stack.add(route);
    });
  }

  void _back() {
    if (_stack.length <= 1) {
      return;
    }
    setState(() {
      _stack.removeLast();
    });
  }

  Future<void> _bootstrapPermissionCenter() async {
    final controller = AppScope.of(context);
    final shown = await controller.hasShownPermissionCenter();
    if (!mounted) {
      return;
    }

    setState(() {
      _permissionCenterStateLoaded = true;
      _permissionCenterShownOnce = shown;
    });

    if (!shown) {
      await _openPermissionCenter(firstRun: true);
    }
  }

  Future<void> _openPermissionCenter({required bool firstRun}) async {
    if (_permissionSheetOpen) {
      return;
    }

    final controller = AppScope.of(context);
    setState(() {
      _permissionSheetOpen = true;
      _permissionCenterShownOnce = true;
      _permissionReminderDismissedForSession = false;
      if (firstRun) {
        _skipReminderThisSession = true;
      }
    });

    await openPermissionCenter(
      context: context,
      controller: controller,
      firstRun: firstRun,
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
    final controller = AppScope.of(context);
    final showReminder = _permissionCenterStateLoaded &&
        _permissionCenterShownOnce &&
        controller.hasBlockingPermissions &&
        !_permissionSheetOpen &&
        !_permissionReminderDismissedForSession &&
        !_skipReminderThisSession;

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
                  missingCount: controller.blockingPermissions.length,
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

  Widget _buildScreen(String route) {
    final onBack = _stack.length > 1 ? _back : null;

    return switch (route) {
      AppRoutes.home => HomeScreen(
          currentRoute: route,
          onNavigate: _navigate,
        ),
      AppRoutes.connect => ConnectScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.devicesLab => DevicesLabScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.wards => WardsScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.monitor => MonitorScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.medicalCard => MedicalCardScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.profile => ProfileScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      AppRoutes.settings => SettingsScreen(
          currentRoute: route,
          onNavigate: _navigate,
          onBack: onBack,
        ),
      _ => HomeScreen(
          currentRoute: AppRoutes.home,
          onNavigate: _navigate,
        ),
    };
  }
}
