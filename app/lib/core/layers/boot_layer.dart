import '../models/flash_message.dart';
import '../models/forms.dart';
import '../models/platform_bridge_models.dart';
import '../services/gps_policy_service.dart';
import '../services/location_capture_service.dart';
import '../services/platform_bridge_service.dart';
import 'notifications_layer.dart';

class BootLayerContext {
  const BootLayerContext({
    required this.platformBridgeService,
    required this.locationCaptureService,
    required this.gpsPolicyService,
    required this.notificationsContext,
    required this.readSettings,
    required this.readHeadlessRuntimeOwnsCollection,
    required this.formatTimestampLabel,
    required this.refreshActiveDeviceRuntimeState,
    required this.refreshLocalDatabaseState,
    required this.tryAutoRefreshAfterResume,
    required this.runGpsPolicyTick,
  });

  final PlatformBridgeService platformBridgeService;
  final LocationCaptureService locationCaptureService;
  final GpsPolicyService gpsPolicyService;
  final NotificationsLayerContext notificationsContext;
  final AppSettings Function() readSettings;
  final bool Function() readHeadlessRuntimeOwnsCollection;
  final String Function(String? isoString) formatTimestampLabel;
  final Future<void> Function() refreshActiveDeviceRuntimeState;
  final Future<void> Function() refreshLocalDatabaseState;
  final Future<void> Function({bool force}) tryAutoRefreshAfterResume;
  final Future<GpsPolicyOutcome> Function() runGpsPolicyTick;
}

class BootRestoreOutcome {
  const BootRestoreOutcome({
    required this.handled,
    required this.runtimeSnapshot,
    this.flash,
  });

  final bool handled;
  final PlatformRuntimeSnapshot runtimeSnapshot;
  final FlashMessage? flash;
}

class BootLayer {
  BootLayer._();

  static Future<PlatformRuntimeSnapshot> ensureBackgroundRuntime(
    BootLayerContext context, {
    required String reason,
  }) {
    return context.platformBridgeService.startBackgroundRuntime(reason: reason);
  }

  static Future<BootRestoreOutcome> restoreAfterBoot(
    BootLayerContext context,
  ) =>
      _BootLayerRuntime(context).restoreAfterBoot();
}

class _BootLayerRuntime {
  const _BootLayerRuntime(this.context);

  final BootLayerContext context;

  AppSettings get _settings => context.readSettings();
  bool get _headlessRuntimeOwnsCollection =>
      context.readHeadlessRuntimeOwnsCollection();

  Future<BootRestoreOutcome> restoreAfterBoot() async {
    final signal = await context.platformBridgeService.consumeBootRecoverySignal();
    final currentRuntime = await context.platformBridgeService.inspectRuntime();
    if (!signal.pending) {
      return BootRestoreOutcome(
        handled: false,
        runtimeSnapshot: currentRuntime,
      );
    }

    final bootLabel = signal.hasTimestamp
        ? context.formatTimestampLabel(signal.bootAtIso)
        : 'только что';

    if (_settings.notifyAppRestartedDev) {
      await NotificationsLayer.notifyEventIfAllowed(
        context.notificationsContext,
        key: 'boot_recovery',
        marker: signal.bootAtIso,
        title: 'Watch Guard',
        body:
            'Телефон перезагрузился. Приложение восстановило локальный runtime и проверяет GPS/runtime policy.',
        notificationId: 8802,
      );
    }

    await context.refreshActiveDeviceRuntimeState();
    final runtimeSnapshot = await BootLayer.ensureBackgroundRuntime(
      context,
      reason: 'boot_recovery',
    );

    if (_headlessRuntimeOwnsCollection) {
      await context.refreshLocalDatabaseState();
      return BootRestoreOutcome(
        handled: true,
        runtimeSnapshot: runtimeSnapshot,
        flash: FlashMessage(
          tone: FlashTone.success,
          text:
              'После ребута headless runtime уже активен и сам продолжает GPS/BLE сбор, boot: $bootLabel.',
        ),
      );
    }

    final access = await context.locationCaptureService.inspectAccess();
    if (!access.serviceEnabled || !access.permissionGranted) {
      return BootRestoreOutcome(
        handled: true,
        runtimeSnapshot: runtimeSnapshot,
        flash: const FlashMessage(
          tone: FlashTone.info,
          text:
              'После ребута runtime восстановлен, но GPS пока не активен: проверь геолокацию и системные сервисы.',
        ),
      );
    }

    await context.gpsPolicyService.triggerNow(
      settings: _settings,
      onTick: context.runGpsPolicyTick,
    );
    await context.tryAutoRefreshAfterResume(force: true);
    return BootRestoreOutcome(
      handled: true,
      runtimeSnapshot: runtimeSnapshot,
      flash: FlashMessage(
        tone: FlashTone.success,
        text:
            'После ребута локальный runtime восстановлен. GPS policy снова запущен, boot: $bootLabel.',
      ),
    );
  }
}
