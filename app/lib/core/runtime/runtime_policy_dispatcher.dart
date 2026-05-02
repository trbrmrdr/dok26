enum RuntimePolicyStep {
  syncServerPolicy,
  captureGps,
  refreshWatch,
  uploadPending,
  checkAppUpdate,
}

extension RuntimePolicyStepLabel on RuntimePolicyStep {
  String get label {
    switch (this) {
      case RuntimePolicyStep.syncServerPolicy:
        return 'sync_server_policy';
      case RuntimePolicyStep.captureGps:
        return 'capture_gps';
      case RuntimePolicyStep.refreshWatch:
        return 'refresh_watch';
      case RuntimePolicyStep.uploadPending:
        return 'upload_pending';
      case RuntimePolicyStep.checkAppUpdate:
        return 'check_app_update';
    }
  }

  int get priority {
    switch (this) {
      case RuntimePolicyStep.syncServerPolicy:
        return 10;
      case RuntimePolicyStep.captureGps:
        return 20;
      case RuntimePolicyStep.refreshWatch:
        return 30;
      case RuntimePolicyStep.uploadPending:
        return 40;
      case RuntimePolicyStep.checkAppUpdate:
        return 50;
    }
  }
}

class RuntimeModulePolicyRequest {
  const RuntimeModulePolicyRequest({
    required this.module,
    required this.step,
    required this.supported,
    required this.enabled,
    required this.due,
    this.blocked = false,
    this.reason = '',
    this.context = const <String, Object?>{},
  });

  final String module;
  final RuntimePolicyStep step;
  final bool supported;
  final bool enabled;
  final bool due;
  final bool blocked;
  final String reason;
  final Map<String, Object?> context;

  bool get scheduled => supported && enabled && due && !blocked;

  String get decisionStatus {
    if (!supported) {
      return 'unsupported';
    }
    if (!enabled) {
      return 'disabled';
    }
    if (blocked) {
      return 'blocked';
    }
    if (!due) {
      return 'fresh';
    }
    return 'scheduled';
  }

  String get effectiveReason {
    final trimmed = reason.trim();
    if (trimmed.isNotEmpty) {
      return trimmed;
    }
    switch (decisionStatus) {
      case 'unsupported':
        return 'module_unsupported';
      case 'disabled':
        return 'module_disabled_by_policy';
      case 'blocked':
        return 'module_blocked';
      case 'fresh':
        return 'latest_data_fresh';
      case 'scheduled':
        return 'module_due';
      default:
        return decisionStatus;
    }
  }
}

class RuntimePolicyScheduledStep {
  const RuntimePolicyScheduledStep({
    required this.step,
    required this.request,
  });

  final RuntimePolicyStep step;
  final RuntimeModulePolicyRequest request;
}

class RuntimePolicyDecision {
  const RuntimePolicyDecision({
    required this.requests,
    required this.steps,
  });

  final List<RuntimeModulePolicyRequest> requests;
  final List<RuntimePolicyScheduledStep> steps;

  bool get hasSteps => steps.isNotEmpty;
}

class RuntimePolicyDispatcher {
  RuntimePolicyDispatcher._();

  static RuntimePolicyDecision decide(
    Iterable<RuntimeModulePolicyRequest> requests,
  ) {
    final requestList = requests.toList(growable: false);
    final scheduled = requestList
        .where((request) => request.scheduled)
        .map(
          (request) => RuntimePolicyScheduledStep(
            step: request.step,
            request: request,
          ),
        )
        .toList(growable: true)
      ..sort((left, right) {
        final priority = left.step.priority.compareTo(right.step.priority);
        if (priority != 0) {
          return priority;
        }
        return left.request.module.compareTo(right.request.module);
      });

    return RuntimePolicyDecision(
      requests: requestList,
      steps: scheduled.toList(growable: false),
    );
  }

  static bool isStale(String? isoString, {required int seconds}) {
    if (isoString == null || isoString.isEmpty) {
      return true;
    }
    final parsed = DateTime.tryParse(isoString)?.toUtc();
    if (parsed == null) {
      return true;
    }
    return DateTime.now().toUtc().difference(parsed) >=
        Duration(seconds: boundedSeconds(seconds, maxSeconds: 86400));
  }

  static int boundedSeconds(int value, {required int maxSeconds}) {
    if (value < 1) {
      return 1;
    }
    if (value > maxSeconds) {
      return maxSeconds;
    }
    return value;
  }
}
