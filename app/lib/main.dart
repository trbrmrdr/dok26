import 'dart:async';
import 'dart:developer' as developer;
import 'dart:ui';

import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'core/runtime/app_debug_console.dart';
import 'core/state/background_runtime.dart';
import 'core/state/app_controller.dart';
import 'core/state/app_scope.dart';
import 'features/screens/app_root.dart';

void _bootLog(String message) {
  AppDebugConsole.log('boot', message);
  developer.log(message, name: 'WatchGuardBoot');
  // ignore: avoid_print
  print('WG_BOOT $message');
}

Future<void> main() async {
  AppDebugConsole.log('boot', 'main: entered');
  // ignore: avoid_print
  print('WG_BOOT main: entered');
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    AppDebugConsole.log(
      'flutter',
      details.exceptionAsString(),
      error: details.exception,
      stackTrace: details.stack,
    );
    // ignore: avoid_print
    print('WG_BOOT flutter_error: ${details.exceptionAsString()}');
    final stack = details.stack;
    if (stack != null) {
      // ignore: avoid_print
      print('WG_BOOT flutter_error_stack: $stack');
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    AppDebugConsole.log(
      'platform',
      'Unhandled platform error.',
      error: error,
      stackTrace: stack,
    );
    // ignore: avoid_print
    print('WG_BOOT platform_error: $error');
    // ignore: avoid_print
    print('WG_BOOT platform_error_stack: $stack');
    return false;
  };
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    _bootLog('main: binding initialized');
    final controller = await AppController.bootstrap();
    _bootLog('main: controller bootstrap complete');
    runApp(WatchGuardApp(controller: controller));
    _bootLog('main: runApp called');
  }, (error, stack) {
    AppDebugConsole.log(
      'zone',
      'Unhandled zone error.',
      error: error,
      stackTrace: stack,
    );
    // ignore: avoid_print
    print('WG_BOOT zone_error: $error');
    // ignore: avoid_print
    print('WG_BOOT zone_error_stack: $stack');
  });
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
    _bootLog('app: initState');
    _lifecycleListener = AppLifecycleListener(
      onStateChange: (state) {
        widget.controller.onAppLifecycleChanged(state);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootLog('app: firstFrameCallback');
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 1500), () async {
          _bootLog('app: delayedRuntimeInit');
          await widget.controller.startRuntimeInitialization();
        }),
      );
    });
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _bootLog('app: build');
    return AppScope(
      controller: widget.controller,
      child: MaterialApp(
        title: 'Watch Guard',
        debugShowCheckedModeBanner: false,
        theme: buildLightAppTheme(),
        darkTheme: buildDarkAppTheme(),
        themeMode: ThemeMode.system,
        home: const AppRoot(),
      ),
    );
  }
}
