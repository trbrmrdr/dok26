enum AppPermissionStatus {
  granted,
  requestable,
  needsSettings,
  serviceDisabled,
  blocked,
}

enum AppPermissionActionIntent {
  request,
  refresh,
  openAppSettings,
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
