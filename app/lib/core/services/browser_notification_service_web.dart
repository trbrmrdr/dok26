// ignore_for_file: avoid_web_libraries_in_flutter

import 'dart:html' as html;

import 'browser_notification_service.dart';

class _WebBrowserNotificationService extends BrowserNotificationService {
  const _WebBrowserNotificationService();

  @override
  Future<BrowserNotificationPermissionStatus> inspectPermission() async {
    if (!html.Notification.supported) {
      return BrowserNotificationPermissionStatus.unsupported;
    }
    return _mapPermission(html.Notification.permission);
  }

  @override
  Future<BrowserNotificationPermissionStatus> requestPermission() async {
    final current = await inspectPermission();
    if (current == BrowserNotificationPermissionStatus.unsupported ||
        current == BrowserNotificationPermissionStatus.granted ||
        current == BrowserNotificationPermissionStatus.denied) {
      return current;
    }

    final permission = await html.Notification.requestPermission();
    return _mapPermission(permission);
  }

  @override
  Future<bool> showLocalNotification({
    required String title,
    required String body,
    int? notificationId,
  }) async {
    if (await inspectPermission() !=
        BrowserNotificationPermissionStatus.granted) {
      return false;
    }

    try {
      html.Notification(
        title,
        body: body,
        tag: notificationId?.toString(),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  BrowserNotificationPermissionStatus _mapPermission(String? permission) {
    return switch (permission) {
      'granted' => BrowserNotificationPermissionStatus.granted,
      'denied' => BrowserNotificationPermissionStatus.denied,
      'default' => BrowserNotificationPermissionStatus.prompt,
      _ => BrowserNotificationPermissionStatus.unsupported,
    };
  }
}

BrowserNotificationService createBrowserNotificationServiceImpl() {
  return const _WebBrowserNotificationService();
}
