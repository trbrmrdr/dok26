import 'dart:async';
import 'dart:developer' as developer;

import 'app_debug_console.dart';
import 'runtime_log_store.dart';

export 'runtime_log_store.dart' show RuntimeLogSanitizer, RuntimeLogStore;

void runtimeLog(
  String scope,
  String message, {
  String? level,
  Iterable<String> tags = const <String>[],
  Map<String, Object?> context = const <String, Object?>{},
  Object? error,
  StackTrace? stackTrace,
  bool persist = true,
}) {
  final line = '[$scope] $message';
  AppDebugConsole.log(
    scope,
    message,
    error: error,
    stackTrace: stackTrace,
    persist: false,
  );
  if (persist) {
    unawaited(
      RuntimeLogStore.appendEvent(
        scope: scope,
        level: level,
        message: message,
        tags: tags,
        context: context,
        error: error,
        stackTrace: stackTrace,
      ),
    );
  }
  developer.log(
    line,
    name: 'WatchGuardRuntime',
    error: error,
    stackTrace: stackTrace,
  );
  // ignore: avoid_print
  print('WG_RUNTIME $line');
  if (error != null) {
    // ignore: avoid_print
    print('WG_RUNTIME [$scope] error: $error');
  }
  if (stackTrace != null) {
    // ignore: avoid_print
    print('WG_RUNTIME [$scope] stack: $stackTrace');
  }
}
