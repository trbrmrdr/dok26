import 'package:flutter/material.dart';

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

  String get _currentRoute => _stack.isEmpty ? AppRoutes.home : _stack.last;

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

  @override
  Widget build(BuildContext context) {
    return _buildScreen(_currentRoute);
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
