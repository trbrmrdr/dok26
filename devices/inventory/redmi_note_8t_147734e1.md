# Redmi Note 8T / 147734e1

## Identity

- manufacturer: `Xiaomi`
- model: `Redmi Note 8T`
- device: `willow`
- Android: `10`
- SDK: `29`
- MIUI: `V12`

## Current Findings

- `adb root` не работает:
  `adbd cannot run as root in production builds`
- companion app часов установлено:
  `com.yingsheng.hayloufun`
- launcher activity:
  `com.liesheng.hayloufun.SplashActivity`
- app держит BLE/GATT соединение с устройством:
  `20:1B:88:F8:99:F4`
- в `dumpsys bluetooth_manager` видно:
  - LE scan от `com.yingsheng.hayloufun`
  - GATT client connection от `com.yingsheng.hayloufun`
- на самом телефоне нет локального сенсора heart rate;
  значит пульс не рождается на телефоне и должен приходить с часов.

## Interpretation

Текущая наиболее вероятная схема:

`Haylou watch -> BLE -> Haylou Fun app -> локальная база/кэш app -> vendor API и/или app UI`

Это значит:

- читать пульс из web напрямую нельзя;
- первая точка исследования: `Haylou Fun`;
- дальше нужно понять:
  - хранит ли app данные локально;
  - пишет ли что-то в Android health layer;
  - можно ли снимать данные через логкат/сетевой трафик/локальные файлы.

## Next Checks

1. Открыть `Haylou Fun` и снять `adb_watch_logcat.sh`.
2. Проверить, меняется ли GATT activity при открытии карточки пульса.
3. Проверить сетевые запросы app во время sync.
4. Понять, есть ли локальные экспортируемые файлы/базы без root.

