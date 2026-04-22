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

class NotificationPreviewPayload {
  const NotificationPreviewPayload({
    required this.title,
    required this.body,
    required this.id,
  });

  final String title;
  final String body;
  final int id;
}

class NotificationsLayerContext {
  const NotificationsLayerContext({
    required this.platformBridgeService,
  });

  final PlatformBridgeService platformBridgeService;
}

class NotificationsLayer {
  NotificationsLayer._();

  static NotificationPreviewPayload previewPayload(String type) {
    return switch (type) {
      'new_data' => const NotificationPreviewPayload(
          title: 'Watch Guard',
          body: 'Проверка уведомления: новые локальные данные сохранены в SQLite.',
          id: 8804,
        ),
      'upload_success' => const NotificationPreviewPayload(
          title: 'Watch Guard',
          body:
              'Проверка уведомления: пакет данных успешно отправлен. Реально сработает после серверного этапа.',
          id: 8805,
        ),
      _ => const NotificationPreviewPayload(
          title: 'Watch Guard',
          body:
              'Проверка уведомления: нужен ручной sync, открой companion app и повтори refresh.',
          id: 8803,
        ),
    };
  }

  static Future<NotificationDispatchResult> sendPreview(
    NotificationsLayerContext context,
    String type,
  ) {
    final payload = previewPayload(type);
    return showLocalNotification(
      context,
      title: payload.title,
      body: payload.body,
      notificationId: payload.id,
    );
  }

  static Future<NotificationDispatchResult> showLocalNotification(
    NotificationsLayerContext context, {
    required String title,
    required String body,
    int? notificationId,
  }) async {
    final shown = await context.platformBridgeService.showLocalNotification(
      title: title,
      body: body,
      notificationId: notificationId,
    );
    return NotificationDispatchResult(
      status: shown
          ? NotificationDispatchStatus.shown
          : NotificationDispatchStatus.failed,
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
      context,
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
