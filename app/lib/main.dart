import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'core/state/app_controller.dart';
import 'core/state/app_scope.dart';
import 'features/screens/app_root.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final controller = await AppController.bootstrap();
  runApp(WatchGuardApp(controller: controller));
}

class WatchGuardApp extends StatelessWidget {
  const WatchGuardApp({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: MaterialApp(
        title: 'Watch Guard',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const AppRoot(),
      ),
    );
  }
}
