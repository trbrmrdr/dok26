import '../helpers/time_helper.dart';
import '../layers/storage_layer.dart';
import '../models/discovered_device.dart';
import '../models/forms.dart';
import '../models/local_records.dart';

class CollectorSyncSnapshot {
  const CollectorSyncSnapshot({
    required this.combinedMessage,
    required this.latestSyncIso,
    required this.nextBinding,
  });

  final String combinedMessage;
  final String latestSyncIso;
  final DeviceBinding nextBinding;
}

class MetricPersistenceOptions {
  const MetricPersistenceOptions({
    required this.storageContext,
    required this.wardId,
    required this.deviceId,
    required this.result,
    required this.sourceAdapterId,
    required this.idPrefix,
    required this.nowIso,
    required this.initialPulse,
    required this.initialSpo2,
    required this.initialBattery,
    this.skipRowsWithoutData = false,
    this.allowBatteryOnlySampleRows = false,
    this.allowBatteryOnlySingleRow = false,
  });

  final StorageLayerContext storageContext;
  final String wardId;
  final String deviceId;
  final DeviceMetricsResult result;
  final String sourceAdapterId;
  final String idPrefix;
  final String nowIso;
  final int initialPulse;
  final int initialSpo2;
  final int initialBattery;
  final bool skipRowsWithoutData;
  final bool allowBatteryOnlySampleRows;
  final bool allowBatteryOnlySingleRow;
}

class RuntimeDataCore {
  RuntimeDataCore._();

  static const String systemHealthVirtualDeviceId = 'android-health-connect';

  static CollectorSyncSnapshot buildCollectorSyncSnapshot({
    required DeviceBinding currentBinding,
    required DeviceMetricsResult systemResult,
    required DeviceMetricsResult bleResult,
    String? fallbackNowIso,
    String? statusTextOverride,
  }) {
    final combinedMessage =
        statusTextOverride ?? combinedCollectorMessage(systemResult, bleResult);
    final latestSyncIso = latestSyncIsoFromResults(systemResult, bleResult);
    final nowIso = fallbackNowIso ?? TimeHelper.utcNowIso();
    return CollectorSyncSnapshot(
      combinedMessage: combinedMessage,
      latestSyncIso: latestSyncIso,
      nextBinding: currentBinding.copyWith(
        isConnected:
            bleResult.device?.isConnected ?? currentBinding.isConnected,
        bluetoothName: bleResult.device?.name.trim().isNotEmpty == true
            ? bleResult.device!.name.trim()
            : currentBinding.bluetoothName,
        batteryPct: bleResult.batteryPct ?? currentBinding.batteryPct,
        statusText: combinedMessage,
        lastSyncAtIso: latestSyncIso.isEmpty ? nowIso : latestSyncIso,
        gattServices: mapGattServices(bleResult.services),
      ),
    );
  }

  static List<DeviceGattService> mapGattServices(
    List<BleGattServiceInfo> services,
  ) {
    return services
        .map(
          (service) => DeviceGattService(
            uuid: service.uuid,
            isPrimary: service.isPrimary,
            characteristics: service.characteristics
                .map(
                  (item) => DeviceGattCharacteristic(
                    uuid: item.uuid,
                    propertiesLabel: item.propertiesLabel,
                  ),
                )
                .toList(growable: false),
          ),
        )
        .toList(growable: false);
  }

  static String combinedCollectorMessage(
    DeviceMetricsResult systemResult,
    DeviceMetricsResult bleResult,
  ) {
    final parts = <String>[];
    if (systemResult.message.trim().isNotEmpty) {
      parts.add('L1: ${systemResult.message.trim()}');
    }
    if (bleResult.message.trim().isNotEmpty) {
      parts.add('L2: ${bleResult.message.trim()}');
    }
    return parts.isEmpty
        ? 'Android collectors завершили sync.'
        : parts.join(' ');
  }

  static String latestSyncIsoFromResults(
    DeviceMetricsResult systemResult,
    DeviceMetricsResult bleResult,
  ) {
    final samples = <String>[
      systemResult.sampledAtIso,
      bleResult.sampledAtIso,
    ].where((item) => item.trim().isNotEmpty).toList(growable: false);
    if (samples.isEmpty) {
      return '';
    }
    samples.sort();
    return samples.last;
  }

  static Future<int> persistMetricSeries(
      MetricPersistenceOptions options) async {
    final result = options.result;
    final samples = result.samples
        .where((sample) => sample.hasAnyMetric)
        .toList(growable: false);
    final canPersistSingleRow = result.heartRate != null ||
        result.spo2 != null ||
        (options.allowBatteryOnlySingleRow && result.batteryPct != null);
    if (samples.isEmpty && !canPersistSingleRow) {
      return 0;
    }

    var insertedRows = 0;
    if (samples.isNotEmpty) {
      var rollingPulse = options.initialPulse;
      var rollingSpo2 = options.initialSpo2;
      var rollingBattery = result.batteryPct ?? options.initialBattery;
      for (var index = 0; index < samples.length; index += 1) {
        final sample = samples[index];
        rollingPulse = sample.heartRate ?? rollingPulse;
        rollingSpo2 = sample.spo2 ?? rollingSpo2;
        rollingBattery = sample.batteryPct ?? rollingBattery;
        final hasVitals = rollingPulse > 0 || rollingSpo2 > 0;
        final hasBattery = rollingBattery > 0;
        final hasPayload =
            hasVitals || (options.allowBatteryOnlySampleRows && hasBattery);
        if (options.skipRowsWithoutData && !hasPayload) {
          continue;
        }

        final inserted = await StorageLayer.insertVital(
          options.storageContext,
          DeviceVitalRecord(
            id: '${options.idPrefix}-${TimeHelper.utcNow().microsecondsSinceEpoch}-$index',
            wardId: options.wardId,
            deviceId: options.deviceId,
            sourceAdapterId: options.sourceAdapterId,
            measuredAtIso: sample.sampledAtIso.isEmpty
                ? options.nowIso
                : sample.sampledAtIso,
            receivedAtIso: options.nowIso,
            pulse: rollingPulse,
            spo2: rollingSpo2,
            batteryPct: rollingBattery,
            sourcePackageName: sample.sourcePackageName ?? '',
            sourceLabel: sample.sourceLabel ?? '',
            uploadState: 'queued',
          ),
        );
        if (inserted) {
          insertedRows += 1;
        }
      }
      return insertedRows;
    }

    final pulse = result.heartRate ?? options.initialPulse;
    final spo2 = result.spo2 ?? options.initialSpo2;
    final battery = result.batteryPct ?? options.initialBattery;
    final hasVitals = pulse > 0 || spo2 > 0;
    final hasPayload =
        hasVitals || (options.allowBatteryOnlySingleRow && battery > 0);
    if (options.skipRowsWithoutData && !hasPayload) {
      return 0;
    }

    final inserted = await StorageLayer.insertVital(
      options.storageContext,
      DeviceVitalRecord(
        id: '${options.idPrefix}-${TimeHelper.utcNow().microsecondsSinceEpoch}',
        wardId: options.wardId,
        deviceId: options.deviceId,
        sourceAdapterId: options.sourceAdapterId,
        measuredAtIso:
            result.sampledAtIso.isEmpty ? options.nowIso : result.sampledAtIso,
        receivedAtIso: options.nowIso,
        pulse: pulse,
        spo2: spo2,
        batteryPct: battery,
        sourcePackageName: result.sourcePackageName ?? '',
        sourceLabel: result.sourceLabel ?? '',
        uploadState: 'queued',
      ),
    );
    return inserted ? 1 : 0;
  }

  static Future<int> persistSupplementalMetrics({
    required StorageLayerContext storageContext,
    required String wardId,
    required String deviceId,
    required String sourceAdapterId,
    required DeviceMetricsResult result,
    required String idPrefix,
    required String nowIso,
  }) async {
    var insertedRows = 0;
    if (result.steps != null && result.steps! > 0) {
      final inserted = await StorageLayer.insertMetric(
        storageContext,
        DeviceMetricRecord(
          id: '$idPrefix-steps-${TimeHelper.utcNow().microsecondsSinceEpoch}',
          wardId: wardId,
          deviceId: deviceId,
          sourceAdapterId: sourceAdapterId,
          metricKey: 'steps',
          unit: 'steps',
          measuredAtIso:
              result.sampledAtIso.isEmpty ? nowIso : result.sampledAtIso,
          receivedAtIso: nowIso,
          valueInt: result.steps,
          valueDouble: null,
          windowStartIso: null,
          windowEndIso: null,
          sourcePackageName: result.sourcePackageName ?? '',
          sourceLabel: result.sourceLabel ?? '',
          uploadState: 'queued',
        ),
      );
      if (inserted) {
        insertedRows += 1;
      }
    }
    return insertedRows;
  }
}
