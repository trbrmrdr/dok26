import '../services/browser_notification_service.dart';
import '../services/local_cache_service.dart';
import '../services/platform_bridge_service.dart';

enum NotificationDispatchStatus { shown, skipped, failed }

class NotificationDispatchResult {
  const NotificationDispatchResult({
    required this.status,
  });

  final NotificationDispatchStatus status;

  bool get shown => status == NotificationDispatchStatus.shown;
  bool get skipped => status == NotificationDispatchStatus.skipped;
}

class NotificationsLayerContext {
  const NotificationsLayerContext({
    required this.platformBridgeService,
    required this.browserNotificationService,
  });

  final PlatformBridgeService platformBridgeService;
  final BrowserNotificationService browserNotificationService;
}

class NotificationsLayer {
  NotificationsLayer._();

  static Future<NotificationDispatchResult> showLocalNotification(
    NotificationsLayerContext context, {
    required String title,
    required String body,
    int? notificationId,
  }) {
    return _NotificationsLayerRuntime(context).showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
  }

  static Future<NotificationDispatchResult> showProgressNotification(
    NotificationsLayerContext context, {
    required String title,
    required String body,
    required int notificationId,
    required int progress,
    bool indeterminate = false,
    bool ongoing = true,
  }) {
    return _NotificationsLayerRuntime(context).showProgressNotification(
      title: title,
      body: body,
      notificationId: notificationId,
      progress: progress,
      indeterminate: indeterminate,
      ongoing: ongoing,
    );
  }

  static Future<void> cancelNotification(
    NotificationsLayerContext context, {
    required int notificationId,
  }) {
    return _NotificationsLayerRuntime(context).cancelNotification(
      notificationId: notificationId,
    );
  }

  static Future<NotificationDispatchResult> notifyEventIfAllowed(
    NotificationsLayerContext context, {
    required String key,
    required String title,
    required String body,
    required int notificationId,
    String? marker,
    int minMinutes = 0,
  }) {
    return _NotificationsLayerRuntime(context).notifyEventIfAllowed(
      key: key,
      title: title,
      body: body,
      notificationId: notificationId,
      marker: marker,
      minMinutes: minMinutes,
    );
  }
}

class _NotificationsLayerRuntime {
  const _NotificationsLayerRuntime(this.context);

  final NotificationsLayerContext context;

  Future<NotificationDispatchResult> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  }) async {
    final nativeShown =
        await context.platformBridgeService.showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    if (nativeShown) {
      return const NotificationDispatchResult(
        status: NotificationDispatchStatus.shown,
      );
    }

    final browserShown =
        await context.browserNotificationService.showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    return NotificationDispatchResult(
      status: browserShown
          ? NotificationDispatchStatus.shown
          : NotificationDispatchStatus.failed,
    );
  }

  Future<NotificationDispatchResult> showProgressNotification({
    required String title,
    required String body,
    required int notificationId,
    required int progress,
    bool indeterminate = false,
    bool ongoing = true,
  }) async {
    final nativeShown =
        await context.platformBridgeService.showProgressNotification(
      title: title,
      body: body,
      notificationId: notificationId,
      progress: progress,
      indeterminate: indeterminate,
      ongoing: ongoing,
    );
    return NotificationDispatchResult(
      status: nativeShown
          ? NotificationDispatchStatus.shown
          : NotificationDispatchStatus.failed,
    );
  }

  Future<void> cancelNotification({
    required int notificationId,
  }) {
    return context.platformBridgeService.cancelNotification(
      notificationId: notificationId,
    );
  }

  Future<NotificationDispatchResult> notifyEventIfAllowed({
    required String key,
    required String title,
    required String body,
    required int notificationId,
    String? marker,
    int minMinutes = 0,
  }) async {
    final canNotify = await AppPrefsStore.shouldNotifyEvent(
      key,
      marker: marker,
      minMinutes: minMinutes,
    );
    if (!canNotify) {
      return const NotificationDispatchResult(
        status: NotificationDispatchStatus.skipped,
      );
    }

    final result = await showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    if (result.shown) {
      await AppPrefsStore.markEventNotified(key, marker: marker);
    }
    return result;
  }
}
