import 'dart:math';

import '../helpers/time_helper.dart';
import '../sync/connector_adapter.dart';
import 'app_permission.dart';
import 'forms.dart';
import 'local_records.dart';
import 'server_sync_state.dart';

enum WatchIntegrationCheckStatus { passed, warning, failed, pending }

class WatchIntegrationSummary {
  const WatchIntegrationSummary({
    required this.title,
    required this.subtitle,
    required this.statusLabel,
    required this.status,
    required this.checks,
    required this.passedCount,
    required this.warningCount,
    required this.failedCount,
    required this.pendingCount,
  });

  final String title;
  final String subtitle;
  final String statusLabel;
  final WatchIntegrationCheckStatus status;
  final List<WatchIntegrationCheck> checks;
  final int passedCount;
  final int warningCount;
  final int failedCount;
  final int pendingCount;
}

class WatchIntegrationCheck {
  const WatchIntegrationCheck({
    required this.title,
    required this.detail,
    required this.statusLabel,
    required this.status,
  });

  final String title;
  final String detail;
  final String statusLabel;
  final WatchIntegrationCheckStatus status;
}

class WatchDiagnosticsContext {
  const WatchDiagnosticsContext({
    required this.activeDevice,
    required this.selectedAdapterId,
    required this.permissionAttentionItems,
    required this.healthConnectPermissionsGranted,
    required this.missingHealthConnectPermissions,
    required this.hasHealthConnectAvailable,
    required this.hasHealthConnectPacket,
    required this.healthConnectStatusMessage,
    required this.healthConnectStatusLabel,
    required this.currentWardStorageId,
    required this.recentDeviceStateRecords,
    required this.recentVitalRecords,
    required this.recentMetricRecords,
    required this.localDatabaseSummary,
    required this.serverSyncState,
    required this.uploadEnabled,
    required this.latestSyncSeconds,
    required this.localQueueStatusLabel,
    required this.serverUnavailableLabel,
    required this.lastSuccessfulServerSyncIso,
    required this.formatTimestampLabel,
  });

  final DeviceBinding? activeDevice;
  final String selectedAdapterId;
  final List<AppPermissionState> permissionAttentionItems;
  final bool healthConnectPermissionsGranted;
  final List<String> missingHealthConnectPermissions;
  final bool hasHealthConnectAvailable;
  final bool hasHealthConnectPacket;
  final String healthConnectStatusMessage;
  final String healthConnectStatusLabel;
  final String currentWardStorageId;
  final List<DeviceStateRecord> recentDeviceStateRecords;
  final List<DeviceVitalRecord> recentVitalRecords;
  final List<DeviceMetricRecord> recentMetricRecords;
  final LocalDatabaseSummary localDatabaseSummary;
  final ServerSyncState serverSyncState;
  final bool uploadEnabled;
  final int latestSyncSeconds;
  final String localQueueStatusLabel;
  final String serverUnavailableLabel;
  final String lastSuccessfulServerSyncIso;
  final String Function(String iso) formatTimestampLabel;
}

class WatchDiagnostics {
  const WatchDiagnostics._();

  static WatchIntegrationSummary build(WatchDiagnosticsContext context) {
    final checks = buildChecks(context);
    final failedCount = checks
        .where((item) => item.status == WatchIntegrationCheckStatus.failed)
        .length;
    final warningCount = checks
        .where((item) => item.status == WatchIntegrationCheckStatus.warning)
        .length;
    final pendingCount = checks
        .where((item) => item.status == WatchIntegrationCheckStatus.pending)
        .length;
    final passedCount = checks
        .where((item) => item.status == WatchIntegrationCheckStatus.passed)
        .length;
    final status = failedCount > 0
        ? WatchIntegrationCheckStatus.failed
        : warningCount > 0 || pendingCount > 0
            ? WatchIntegrationCheckStatus.warning
            : WatchIntegrationCheckStatus.passed;
    final device = context.activeDevice;
    final adapter =
        ConnectorRegistry.byId(device?.adapterId ?? context.selectedAdapterId);
    final title = device == null
        ? 'Помощник подключения'
        : '${device.watchModel} · ${adapter.label}';
    final statusLabel = failedCount > 0
        ? '$passedCount/${checks.length} OK'
        : warningCount > 0 || pendingCount > 0
            ? '$passedCount/${checks.length} частично'
            : 'все контуры OK';
    final subtitle = device == null
        ? 'Проверяем, что выбраны часы, выданы права, источник данных отвечает и записи уходят дальше.'
        : 'Проверяем выбранный контур: ${adapter.label}, runtime, свежие записи и серверную очередь.';
    return WatchIntegrationSummary(
      title: title,
      subtitle: subtitle,
      statusLabel: statusLabel,
      status: status,
      checks: checks,
      passedCount: passedCount,
      warningCount: warningCount,
      failedCount: failedCount,
      pendingCount: pendingCount,
    );
  }

  static List<WatchIntegrationCheck> buildChecks(
    WatchDiagnosticsContext context,
  ) {
    final device = context.activeDevice;
    final adapter =
        ConnectorRegistry.byId(device?.adapterId ?? context.selectedAdapterId);
    return <WatchIntegrationCheck>[
      _activeWatchCheck(context),
      _adapterCheck(device, adapter),
      _permissionsCheck(context),
      _runtimeBridgeCheck(context, device, adapter),
      _freshDataCheck(context, device),
      _serverQueueCheck(context, device),
    ];
  }

  static String latestIso(List<String> values) {
    String latestRaw = '';
    DateTime? latestDate;
    for (final value in values) {
      final trimmed = value.trim();
      if (trimmed.isEmpty) {
        continue;
      }
      final parsed = DateTime.tryParse(trimmed)?.toUtc();
      if (parsed == null) {
        latestRaw = latestRaw.isEmpty ? trimmed : latestRaw;
        continue;
      }
      if (latestDate == null || parsed.isAfter(latestDate)) {
        latestDate = parsed;
        latestRaw = trimmed;
      }
    }
    return latestRaw;
  }

  static bool sourceMatchesAdapter(String sourceAdapterId, String adapterId) {
    final source = sourceAdapterId.trim();
    if (source == adapterId || source.startsWith('${adapterId}_')) {
      return true;
    }
    return switch (adapterId) {
      'health_layer' => source == 'android_health_layer' ||
          source == 'android_health_background',
      'xiaomi_wearable_sdk' => source == 'xiaomi_wearable_sdk',
      'haylou_fitcloud_sdk' => source == 'haylou_fitcloud_sdk',
      'zepp_app_sdk' => source == 'zepp_app_sdk',
      'vendor_sdk' => source == 'android_ble_metrics' ||
          source == 'android_collectors' ||
          source == 'android_ble_background',
      _ => false,
    };
  }

  static WatchIntegrationCheck _activeWatchCheck(
    WatchDiagnosticsContext context,
  ) {
    final device = context.activeDevice;
    if (device == null) {
      if (context.hasHealthConnectAvailable) {
        return WatchIntegrationCheck(
          title: 'Источник выбран',
          detail: context.hasHealthConnectPacket
              ? 'Активной SDK-интеграции нет, но системный Health Connect уже отдаёт реальные данные.'
              : 'Активной SDK-интеграции нет. Можно работать через системный Health Connect, когда companion app запишет данные.',
          statusLabel: context.hasHealthConnectPacket
              ? 'Health Connect'
              : 'system layer',
          status: context.hasHealthConnectPacket
              ? WatchIntegrationCheckStatus.passed
              : WatchIntegrationCheckStatus.warning,
        );
      }
      return const WatchIntegrationCheck(
        title: 'Часы выбраны',
        detail:
            'Нет активной SDK-интеграции и системный Health Connect недоступен.',
        statusLabel: 'нет источника',
        status: WatchIntegrationCheckStatus.failed,
      );
    }
    return WatchIntegrationCheck(
      title: 'Часы выбраны',
      detail: device.companionApp.trim().isEmpty
          ? '${device.watchModel} активны в приложении.'
          : '${device.watchModel} активны, companion: ${device.companionApp}.',
      statusLabel: 'выбраны',
      status: WatchIntegrationCheckStatus.passed,
    );
  }

  static WatchIntegrationCheck _adapterCheck(
    DeviceBinding? device,
    ConnectorAdapter adapter,
  ) {
    if (device == null) {
      return WatchIntegrationCheck(
        title: 'Контур интеграции',
        detail: 'Текущий выбранный адаптер: ${adapter.label}.',
        statusLabel: 'ожидает часы',
        status: WatchIntegrationCheckStatus.pending,
      );
    }
    if (adapter.debugOnly) {
      return WatchIntegrationCheck(
        title: 'Контур интеграции',
        detail:
            '${adapter.label} предназначен только для локальной отладки и не должен быть боевым источником данных.',
        statusLabel: 'debug only',
        status: WatchIntegrationCheckStatus.failed,
      );
    }
    return WatchIntegrationCheck(
      title: 'Контур интеграции',
      detail: '${device.layerLabel}: ${adapter.description}',
      statusLabel: adapter.label,
      status: WatchIntegrationCheckStatus.passed,
    );
  }

  static WatchIntegrationCheck _permissionsCheck(
    WatchDiagnosticsContext context,
  ) {
    final attention = context.permissionAttentionItems;
    if (attention.isEmpty) {
      return const WatchIntegrationCheck(
        title: 'Разрешения',
        detail: 'Блокирующих разрешений для текущего контура нет.',
        statusLabel: 'OK',
        status: WatchIntegrationCheckStatus.passed,
      );
    }
    final blocking = attention.where((item) => item.isBlocking).length;
    final labels =
        attention.map((item) => item.definition.title).take(3).join(', ');
    return WatchIntegrationCheck(
      title: 'Разрешения',
      detail: blocking > 0
          ? 'Нужно выдать: $labels.'
          : 'Есть необязательные пункты внимания: $labels.',
      statusLabel: blocking > 0 ? '$blocking блок.' : 'частично',
      status: blocking > 0
          ? WatchIntegrationCheckStatus.failed
          : WatchIntegrationCheckStatus.warning,
    );
  }

  static WatchIntegrationCheck _runtimeBridgeCheck(
    WatchDiagnosticsContext context,
    DeviceBinding? device,
    ConnectorAdapter adapter,
  ) {
    if (device == null) {
      if (context.hasHealthConnectAvailable) {
        return WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail: context.healthConnectStatusMessage,
          statusLabel: context.hasHealthConnectPacket ? 'читает' : 'готов',
          status: context.hasHealthConnectPacket
              ? WatchIntegrationCheckStatus.passed
              : WatchIntegrationCheckStatus.warning,
        );
      }
      return const WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail:
            'Проверка начнётся после выбора SDK-интеграции или включения Health Connect.',
        statusLabel: 'ожидает',
        status: WatchIntegrationCheckStatus.pending,
      );
    }

    if (device.adapterId == 'health_layer') {
      if (context.healthConnectPermissionsGranted &&
          context.missingHealthConnectPermissions.isEmpty &&
          context.hasHealthConnectAvailable) {
        return WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail: context.healthConnectStatusMessage,
          statusLabel: context.hasHealthConnectPacket ? 'читает' : 'готов',
          status: context.hasHealthConnectPacket
              ? WatchIntegrationCheckStatus.passed
              : WatchIntegrationCheckStatus.warning,
        );
      }
      return WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail: context.healthConnectStatusMessage,
        statusLabel: context.healthConnectStatusLabel,
        status: WatchIntegrationCheckStatus.failed,
      );
    }

    final state = _latestStateForDevice(context, device, matchAdapter: true);
    if (device.adapterId == 'zepp_app_sdk') {
      if (state == null) {
        return const WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail:
              'Zepp App SDK ещё не запускался из этого приложения. Нужен первый SDK read/sync.',
          statusLabel: 'не проверен',
          status: WatchIntegrationCheckStatus.pending,
        );
      }
      if (state.syncState == 'zepp_app_sdk_saved') {
        return WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail: state.statusText,
          statusLabel: 'SDK ответил',
          status: WatchIntegrationCheckStatus.passed,
        );
      }
      if (state.syncState == 'zepp_app_sdk_empty') {
        return WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail: state.statusText,
          statusLabel: 'нет данных',
          status: WatchIntegrationCheckStatus.warning,
        );
      }
      return WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail: state.statusText.isEmpty ? device.statusText : state.statusText,
        statusLabel: 'ошибка SDK',
        status: WatchIntegrationCheckStatus.failed,
      );
    }

    if (device.adapterId == 'xiaomi_wearable_sdk') {
      if (state == null) {
        return const WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail:
              'Xiaomi watch/app SDK bridge ещё не подключён в этой сборке. Рабочий путь для Redmi/Xiaomi сейчас — Mi Fitness -> Health Connect.',
          statusLabel: 'SDK не готов',
          status: WatchIntegrationCheckStatus.pending,
        );
      }
      if (state.syncState == 'xiaomi_wearable_sdk_saved') {
        return WatchIntegrationCheck(
          title: 'Bridge / подключение',
          detail: state.statusText,
          statusLabel: 'SDK ответил',
          status: WatchIntegrationCheckStatus.passed,
        );
      }
      return WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail: state.statusText.isEmpty
            ? 'Xiaomi watch/app SDK не вернул данных.'
            : state.statusText,
        statusLabel: 'SDK нет данных',
        status: WatchIntegrationCheckStatus.warning,
      );
    }

    if (device.isConnected) {
      return WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail: device.statusText,
        statusLabel: 'подключено',
        status: WatchIntegrationCheckStatus.passed,
      );
    }
    if (state != null) {
      return WatchIntegrationCheck(
        title: 'Bridge / подключение',
        detail: state.statusText,
        statusLabel: state.syncState,
        status: WatchIntegrationCheckStatus.warning,
      );
    }
    return WatchIntegrationCheck(
      title: 'Bridge / подключение',
      detail:
          '${adapter.label} ещё не подтвердил live-сессию. Запустите проверку или sync.',
      statusLabel: 'не проверен',
      status: WatchIntegrationCheckStatus.pending,
    );
  }

  static WatchIntegrationCheck _freshDataCheck(
    WatchDiagnosticsContext context,
    DeviceBinding? device,
  ) {
    if (device == null) {
      final vital = _latestVitalForSource(context, 'health_layer');
      final metric = _latestMetricForSource(context, 'health_layer');
      final latest = latestIso(<String>[
        vital?.measuredAtIso ?? '',
        metric?.measuredAtIso ?? '',
      ]);
      if (latest.isNotEmpty) {
        final metricLabel = <String>[
          if (vital != null && vital.pulse > 0) 'pulse ${vital.pulse}',
          if (vital != null && vital.spo2 > 0) 'SpO2 ${vital.spo2}',
          if (metric != null)
            '${metric.metricKey} ${metric.valueInt ?? metric.valueDouble ?? '?'}',
        ].join(' · ');
        return WatchIntegrationCheck(
          title: 'Свежие данные',
          detail:
              '${metricLabel.isEmpty ? 'Health Connect пакет получен' : metricLabel} · ${context.formatTimestampLabel(latest)}.',
          statusLabel: 'Health Connect',
          status: WatchIntegrationCheckStatus.passed,
        );
      }
      return const WatchIntegrationCheck(
        title: 'Свежие данные',
        detail: 'Нет активной SDK-интеграции и ещё нет Health Connect пакета.',
        statusLabel: 'ожидает',
        status: WatchIntegrationCheckStatus.pending,
      );
    }
    final vital = _latestVitalForDevice(context, device, matchAdapter: true);
    final metric = _latestMetricForDevice(context, device, matchAdapter: true);
    final latest = latestIso(<String>[
      vital?.measuredAtIso ?? '',
      metric?.measuredAtIso ?? '',
    ]);
    if (latest.isEmpty) {
      return WatchIntegrationCheck(
        title: 'Свежие данные',
        detail:
            'Пока нет health-записей от ${device.adapterLabel} для этих часов.',
        statusLabel: 'нет пакета',
        status: WatchIntegrationCheckStatus.failed,
      );
    }
    final stale = TimeHelper.isIsoOlderThanSeconds(
      latest,
      max(1, context.latestSyncSeconds),
    );
    final metricLabel = <String>[
      if (vital != null && vital.pulse > 0) 'pulse ${vital.pulse}',
      if (vital != null && vital.spo2 > 0) 'SpO2 ${vital.spo2}',
      if (metric != null)
        '${metric.metricKey} ${metric.valueInt ?? metric.valueDouble ?? '?'}',
    ].join(' · ');
    return WatchIntegrationCheck(
      title: 'Свежие данные',
      detail:
          '${metricLabel.isEmpty ? 'Пакет получен' : metricLabel} · ${context.formatTimestampLabel(latest)}.',
      statusLabel: stale ? 'устарело' : 'свежее',
      status: stale
          ? WatchIntegrationCheckStatus.warning
          : WatchIntegrationCheckStatus.passed,
    );
  }

  static WatchIntegrationCheck _serverQueueCheck(
    WatchDiagnosticsContext context,
    DeviceBinding? device,
  ) {
    final pendingCount = context.localDatabaseSummary.pendingVitalCount +
        context.localDatabaseSummary.pendingMetricCount +
        context.localDatabaseSummary.pendingLocationCount +
        context.localDatabaseSummary.pendingDeviceStateCount;
    if (!context.uploadEnabled) {
      return const WatchIntegrationCheck(
        title: 'Сервер / очередь',
        detail: 'Upload выключен в настройках приложения.',
        statusLabel: 'выключен',
        status: WatchIntegrationCheckStatus.warning,
      );
    }
    if (device == null) {
      return const WatchIntegrationCheck(
        title: 'Сервер / очередь',
        detail: 'Серверный контур проверится после появления устройства.',
        statusLabel: 'ожидает',
        status: WatchIntegrationCheckStatus.pending,
      );
    }
    if (!context.serverSyncState.serverAvailable) {
      return WatchIntegrationCheck(
        title: 'Сервер / очередь',
        detail: context.serverUnavailableLabel,
        statusLabel: 'сервер off',
        status: WatchIntegrationCheckStatus.warning,
      );
    }
    if (pendingCount > 0) {
      return WatchIntegrationCheck(
        title: 'Сервер / очередь',
        detail:
            'Локально есть $pendingCount записей к отправке: ${context.localQueueStatusLabel}.',
        statusLabel: 'есть очередь',
        status: WatchIntegrationCheckStatus.warning,
      );
    }
    if (context.lastSuccessfulServerSyncIso.trim().isEmpty) {
      return const WatchIntegrationCheck(
        title: 'Сервер / очередь',
        detail: 'Очередь пуста, но успешный upload ещё не зафиксирован.',
        statusLabel: 'нет upload',
        status: WatchIntegrationCheckStatus.pending,
      );
    }
    return WatchIntegrationCheck(
      title: 'Сервер / очередь',
      detail:
          'Последняя успешная проверка: ${context.formatTimestampLabel(context.lastSuccessfulServerSyncIso)}.',
      statusLabel: 'OK',
      status: WatchIntegrationCheckStatus.passed,
    );
  }

  static DeviceStateRecord? _latestStateForDevice(
    WatchDiagnosticsContext context,
    DeviceBinding device, {
    bool matchAdapter = false,
  }) {
    for (final record in context.recentDeviceStateRecords) {
      if (record.wardId != context.currentWardStorageId ||
          record.deviceId != device.deviceId) {
        continue;
      }
      if (matchAdapter &&
          !sourceMatchesAdapter(record.sourceAdapterId, device.adapterId)) {
        continue;
      }
      return record;
    }
    return null;
  }

  static DeviceVitalRecord? _latestVitalForDevice(
    WatchDiagnosticsContext context,
    DeviceBinding device, {
    bool matchAdapter = false,
  }) {
    for (final record in context.recentVitalRecords) {
      if (record.wardId != context.currentWardStorageId ||
          record.deviceId != device.deviceId) {
        continue;
      }
      if (matchAdapter &&
          !sourceMatchesAdapter(record.sourceAdapterId, device.adapterId)) {
        continue;
      }
      return record;
    }
    return null;
  }

  static DeviceMetricRecord? _latestMetricForDevice(
    WatchDiagnosticsContext context,
    DeviceBinding device, {
    bool matchAdapter = false,
  }) {
    for (final record in context.recentMetricRecords) {
      if (record.wardId != context.currentWardStorageId ||
          record.deviceId != device.deviceId) {
        continue;
      }
      if (matchAdapter &&
          !sourceMatchesAdapter(record.sourceAdapterId, device.adapterId)) {
        continue;
      }
      return record;
    }
    return null;
  }

  static DeviceVitalRecord? _latestVitalForSource(
    WatchDiagnosticsContext context,
    String adapterId,
  ) {
    for (final record in context.recentVitalRecords) {
      if (record.wardId != context.currentWardStorageId) {
        continue;
      }
      if (sourceMatchesAdapter(record.sourceAdapterId, adapterId)) {
        return record;
      }
    }
    return null;
  }

  static DeviceMetricRecord? _latestMetricForSource(
    WatchDiagnosticsContext context,
    String adapterId,
  ) {
    for (final record in context.recentMetricRecords) {
      if (record.wardId != context.currentWardStorageId) {
        continue;
      }
      if (sourceMatchesAdapter(record.sourceAdapterId, adapterId)) {
        return record;
      }
    }
    return null;
  }
}
