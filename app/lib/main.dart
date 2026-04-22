import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'core/state/background_runtime.dart';
import 'core/state/app_controller.dart';
import 'core/state/app_scope.dart';
import 'features/screens/app_root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await AppController.bootstrap();
  runApp(WatchGuardApp(controller: controller));
}

@pragma('vm:entry-point')
Future<void> backgroundMain() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await BackgroundRuntime.start();
  await Completer<void>().future;
}

class WatchGuardApp extends StatefulWidget {
  const WatchGuardApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<WatchGuardApp> createState() => _WatchGuardAppState();
}

class _WatchGuardAppState extends State<WatchGuardApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        widget.controller.onAppLifecycleChanged(state);
      },
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: widget.controller,
      child: MaterialApp(
        title: 'Watch Guard',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const AppRoot(),
      ),
    );
  }
}
