# 05. Уведомления и фоновые сервисы

## Что уже есть

Сейчас в UI уже есть базовые настройки:

- push enabled
- telegram fallback
- geofence alerts
- weekly digest

Но реального native-слоя уведомлений пока нет.

Также ещё нет:

- автозапуска после ребута;
- фонового scheduler;
- уведомления о старом sync;
- уведомления о том, что приложение поднялось после reboot.

## Нужные типы уведомлений для MVP

Минимум 4:

- `notify_new_data`
- `notify_upload_success`
- `notify_manual_sync_needed`
- `notify_app_restarted_dev`

## Когда уведомлять

### Новые данные

Когда пришёл новый пакет:

- новый pulse
- новый GPS
- новый workout

Для dev это полезно как подтверждение живого канала.

### Успешная отправка

Когда сервер подтвердил batch.

Нужно как отдельный debug/dev флаг, не как production default.

### Нужен ручной sync

Когда:

- данные слишком старые;
- часы подключены, но новых samples нет;
- нужен foreground запуск companion app.

### Приложение поднялось после reboot

Только для разработки.

Нужно видеть:

- сервис стартовал;
- scheduler поднялся;
- можно продолжать сбор.

## Минимальные фоновые сервисы

- `BootLifecycleService`
- `NotificationPolicyService`
- `LocalNotificationService`
- `BackgroundSyncService`

## Что делать следующим этапом

- на Android подключить `BOOT_COMPLETED` + foreground/background worker;
- на iOS завести ограниченный background refresh;
- на web показывать только баннер, без обещаний фоновой работы.

