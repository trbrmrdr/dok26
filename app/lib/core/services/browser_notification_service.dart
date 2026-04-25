import 'browser_notification_service_stub.dart'
    if (dart.library.html) 'browser_notification_service_web.dart';

enum BrowserNotificationPermissionStatus {
  unsupported,
  prompt,
  granted,
  denied,
}

abstract class BrowserNotificationService {
  const BrowserNotificationService();

  Future<BrowserNotificationPermissionStatus> inspectPermission();

  Future<BrowserNotificationPermissionStatus> requestPermission();

  Future<bool> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  });
}

BrowserNotificationService createBrowserNotificationService() =>
    createBrowserNotificationServiceImpl();
