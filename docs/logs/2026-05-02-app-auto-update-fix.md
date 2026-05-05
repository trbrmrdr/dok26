# App auto-update fix

## Цель

Исправить только модуль автоустановки приложения. Серверную логику удаления/хранения APK не менять.

## Текущие факты

- После успешной установки новый процесс приложения может стартовать со старым сохранённым состоянием `awaiting_install_confirmation` или `install_not_completed`.
- UI строится раньше отложенной runtime-проверки обновления, поэтому `AppRoot` может успеть показать “APK уже скачан”.
- Если текущий установленный `versionCode` уже равен сохранённому APK или выше, скачанный APK больше не нужен.
- Для этого случая пользователь не должен видеть prompt, flash или notification.

## Принятые решения

- Работать только в приложении: Flutter/Dart и Android bridge внутри `app/`.
- Не менять серверное хранение APK.
- До первого UI загружать update state через проверку текущей установленной версии.
- Если установленная версия уже покрывает скачанную, тихо удалить локальный APK и сбросить update state.

## Что нельзя ломать

- Автопроверка и автоустановка при открытии приложения должны сохраниться.
- Если на сервере есть более новый APK, приложение должно скачать и открыть установщик как раньше.
- Нотификации прогресса во время реальной загрузки должны остаться.
- Не трогать GPS/watch/upload/server/admin.

## Статус

- `AppUpdateApkFiles` стал общим Android helper для проверки и удаления скачанного APK.
- `MainActivity` и `RuntimeForegroundService` используют общий `hasDownloadedApk`.
- Добавлен Android bridge method `deleteDownloadedApk`.
- `PlatformBridgeService` получил `deleteDownloadedApk`.
- `AppController.bootstrap` теперь загружает update state через `AppUpdateService.loadStateForCurrentInstall`.
- Если `currentVersionCode >= saved.latestVersionCode`, локальный APK удаляется, progress notification отменяется, state сбрасывается в `up_to_date` без message.
- Та же тихая очистка добавлена в `checkForUpdate` и `installLatest`.
- `installAppUpdateImpl` не показывает flash, если service вернул пустое message.

## Проверки

- `/Users/trbrmrdr/Library/Flutter/bin/flutter analyze` в `app` - passed.
- `/Users/trbrmrdr/Library/Flutter/bin/flutter test` в `app` - passed, 25 tests.
- `./gradlew :app:compileDebugKotlin` в `app/android` - passed.
- `bash ./synch_to_server.sh -beta` - passed.
- Published APK: `watch_guard-android-2026-05-02_23-54.apk`.
- Published metadata: `versionCode=44`, `sha256=2622eca6f9794e13230cbcd58608a32c4e7c03aa7254aad5acac52f510e73a6e`.
- Remote metadata verified at `https://dok26.z4m.online/downloads/android-apk.json`.
- Remote APK HEAD verified: HTTP 200, `content-length=61254281`, `content-type=application/vnd.android.package-archive`.

## Definition of done

- После установки уже установленного APK приложение не показывает “APK уже скачан” на первом экране.
- Если скачанный APK относится к текущей или более старой версии, он удаляется локально.
- Очистка проходит тихо: без prompt, flash и новой notification.
- Более новый APK с сервера продолжает проходить обычный download/install flow.
