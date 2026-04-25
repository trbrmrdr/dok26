import 'browser_notification_service.dart';

class _StubBrowserNotificationService extends BrowserNotificationService {
  const _StubBrowserNotificationService();

  @override
  Future<BrowserNotificationPermissionStatus> inspectPermission() async {
    return BrowserNotificationPermissionStatus.unsupported;
  }

  @override
  Future<BrowserNotificationPermissionStatus> requestPermission() async {
    return BrowserNotificationPermissionStatus.unsupported;
  }

  @override
  Future<bool> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  }) async {
    return false;
  }
}

BrowserNotificationService createBrowserNotificationServiceImpl() {
  return const _StubBrowserNotificationService();
}
