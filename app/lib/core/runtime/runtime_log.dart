import 'dart:developer' as developer;

void runtimeLog(
  String scope,
  String message, {
  Object? error,
  StackTrace? stackTrace,
}) {
  final line = '[$scope] $message';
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
