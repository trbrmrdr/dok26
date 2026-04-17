enum DebugPlatform { android, ios, shared }

enum DebugWatchState { verified, documented, pending }

enum DebugMetricState { live, cached, expected }

enum DebugDataOrigin { real, demo, mixed }

class PermissionDefinition {
  const PermissionDefinition({
    required this.id,
    required this.title,
    required this.platform,
    required this.required,
    required this.summary,
    required this.missingText,
  });

  final String id;
  final String title;
  final DebugPlatform platform;
  final bool required;
  final String summary;
  final String missingText;
}

class DevicePermissionState {
  const DevicePermissionState({
    required this.definition,
    required this.granted,
  });

  final PermissionDefinition definition;
  final bool granted;
}

class DebugMetricSeries {
  const DebugMetricSeries({
    required this.id,
    required this.label,
    required this.unit,
    required this.latestLabel,
    required this.history,
    required this.state,
    required this.origin,
    required this.stepSeconds,
    required this.recordedAtLabel,
    required this.updatedAtLabel,
    required this.cadenceLabel,
    required this.note,
  });

  final String id;
  final String label;
  final String unit;
  final String latestLabel;
  final List<int> history;
  final DebugMetricState state;
  final DebugDataOrigin origin;
  final int stepSeconds;
  final String recordedAtLabel;
  final String updatedAtLabel;
  final String cadenceLabel;
  final String note;
}

class DebugHostDevice {
  const DebugHostDevice({
    required this.id,
    required this.name,
    required this.platform,
    required this.osVersion,
    required this.identifier,
    required this.status,
    required this.note,
  });

  final String id;
  final String name;
  final DebugPlatform platform;
  final String osVersion;
  final String identifier;
  final String status;
  final String note;
}

class DebugWatchDevice {
  const DebugWatchDevice({
    required this.id,
    required this.title,
    required this.platform,
    required this.hostDeviceLabel,
    required this.state,
    required this.stateLabel,
    required this.stateNote,
    required this.recommendedAdapterId,
    required this.companionApp,
    required this.bluetoothName,
    required this.firmware,
    required this.dataRoute,
    required this.syncCadence,
    required this.freshnessTarget,
    required this.availableActions,
    required this.syncNowSteps,
    required this.freshnessChecks,
    required this.stepsToConnect,
    required this.troubleshooting,
    required this.limitations,
    required this.supportedDataTypes,
    required this.requiredPermissionIds,
    required this.metrics,
  });

  final String id;
  final String title;
  final DebugPlatform platform;
  final String hostDeviceLabel;
  final DebugWatchState state;
  final String stateLabel;
  final String stateNote;
  final String recommendedAdapterId;
  final String companionApp;
  final String bluetoothName;
  final String firmware;
  final String dataRoute;
  final String syncCadence;
  final String freshnessTarget;
  final List<String> availableActions;
  final List<String> syncNowSteps;
  final List<String> freshnessChecks;
  final List<String> stepsToConnect;
  final List<String> troubleshooting;
  final List<String> limitations;
  final List<String> supportedDataTypes;
  final List<String> requiredPermissionIds;
  final List<DebugMetricSeries> metrics;
}
