import 'runtime_log.dart';

void runtimeModuleEvent({
  required String module,
  required String step,
  required String status,
  String reason = '',
  String? level,
  Iterable<String> tags = const <String>[],
  Map<String, Object?> context = const <String, Object?>{},
  Object? error,
  StackTrace? stackTrace,
  bool persist = true,
}) {
  final normalizedModule = module.trim().isEmpty ? 'runtime' : module.trim();
  final normalizedStep = step.trim().isEmpty ? 'unknown' : step.trim();
  final normalizedStatus = status.trim().isEmpty ? 'unknown' : status.trim();
  final normalizedReason = reason.trim();
  final message = normalizedReason.isEmpty
      ? 'module=$normalizedModule step=$normalizedStep status=$normalizedStatus.'
      : 'module=$normalizedModule step=$normalizedStep status=$normalizedStatus reason=$normalizedReason.';

  runtimeLog(
    normalizedModule,
    message,
    level: level,
    tags: <String>[
      'module_event',
      'policy',
      normalizedModule,
      normalizedStep,
      normalizedStatus,
      ...tags,
    ],
    context: <String, Object?>{
      'module': normalizedModule,
      'step': normalizedStep,
      'status': normalizedStatus,
      if (normalizedReason.isNotEmpty) 'reason': normalizedReason,
      ...context,
    },
    error: error,
    stackTrace: stackTrace,
    persist: persist,
  );
}
