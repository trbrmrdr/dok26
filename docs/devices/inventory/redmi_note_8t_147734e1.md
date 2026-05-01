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
- `su` root работает:
  `uid=0(root) gid=0(root) context=u:r:magisk:s0`
- companion app часов установлено:
  `com.yingsheng.hayloufun`
- launcher activity:
  `com.liesheng.hayloufun.SplashActivity`
- app держит BLE/GATT соединение с устройством:
  `20:1B:88:F8:99:F4`
- точная модель часов уже найдена локально:
  `HAYLOU RT`
- project/model code из MMKV:
  `LS05s`
- firmware из shared prefs:
  `V21.01.004.2.1.1.3.51`
- в `dumpsys bluetooth_manager` видно:
  - LE scan от `com.yingsheng.hayloufun`
  - GATT client connection от `com.yingsheng.hayloufun`
- на самом телефоне нет локального сенсора heart rate;
  значит пульс не рождается на телефоне и должен приходить с часов.
- внутренние данные app уже доступны под root:
  - `shared_prefs`
  - `MMKV`
  - `Room/SQLite`

## Interpretation

Текущая наиболее вероятная схема:

`HAYLOU RT / LS05s -> BLE -> Haylou Fun app -> shared_prefs/MMKV/SQLite -> Health Connect и/или vendor API -> app UI`

Это значит:

- читать пульс из web напрямую нельзя;
- первая точка исследования: `Haylou Fun`;
- дальше нужно разворачивать уже не "поиск", а регулярный pipeline съёма:
  - root pull внутреннего состояния app;
  - live logcat;
  - BLE HCI snoop;
  - сетевой capture при sync.

## Next Checks

1. Открыть `Haylou Fun` и снять `docs/devices/scripts/adb_watch_logcat.sh 147734e1`.
2. Снять root dump через `docs/devices/scripts/adb_haylou_root_pull.sh 147734e1 <out_dir>`.
3. Включить Bluetooth snoop через `docs/devices/scripts/adb_bt_hci_snoop.sh 147734e1 enable`.
4. Повторить измерение пульса/сон/SpO2 и заново снять базу для сравнения.
