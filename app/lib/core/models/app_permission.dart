enum AppPermissionStatus {
  granted,
  partial,
  requestable,
  needsSettings,
  serviceDisabled,
  blocked,
}

enum AppPermissionActionIntent {
  request,
  refresh,
  openAppSettings,
  openInstallUnknownAppsSettings,
  openLocationSettings,
  openBluetoothSettings,
  openHealthConnectSettings,
  openHealthConnectManageAccess,
}

class AppPermissionDefinition {
  const AppPermissionDefinition({
    required this.id,
    required this.title,
    required this.required,
    required this.summary,
    required this.missingText,
  });

  final String id;
  final String title;
  final bool required;
  final String summary;
  final String missingText;
}

class AppPermissionState {
  const AppPermissionState({
    required this.definition,
    required this.status,
    required this.statusLabel,
    required this.statusNote,
    required this.actionLabel,
    required this.actionIntent,
  });

  final AppPermissionDefinition definition;
  final AppPermissionStatus status;
  final String statusLabel;
  final String statusNote;
  final String actionLabel;
  final AppPermissionActionIntent actionIntent;

  bool get granted => status == AppPermissionStatus.granted;

  bool get isBlocking => definition.required && !granted;
}

enum AppPermissionActionOutcomeStatus {
  granted,
  partial,
  denied,
  unchanged,
  openedSettings,
  refreshed,
  unsupported,
  failed,
}

class AppPermissionActionOutcome {
  const AppPermissionActionOutcome({
    required this.permissionId,
    required this.status,
    required this.message,
    required this.openedExternalSurface,
    required this.changed,
    required this.beforeGranted,
    required this.afterGranted,
    required this.remainingPermissionIds,
    required this.remainingPermissionTitles,
  });

  final String permissionId;
  final AppPermissionActionOutcomeStatus status;
  final String message;
  final bool openedExternalSurface;
  final bool changed;
  final bool beforeGranted;
  final bool afterGranted;
  final List<String> remainingPermissionIds;
  final List<String> remainingPermissionTitles;

  bool get hasRemainingPermissions => remainingPermissionIds.isNotEmpty;
}
