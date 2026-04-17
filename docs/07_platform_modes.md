# 07. Android / iOS / Web

## Android

Это основной runtime для MVP.

Здесь должны работать:

- Bluetooth / BLE
- Health Connect
- background jobs
- reboot restore
- rooted research layer

Что уже есть:

- Flutter shell
- Android build
- device lab под Haylou
- модель permission flow

Что ещё не сделано:

- real Health Connect integration
- real BLE bridge
- real rooted collector
- background worker

## iOS

iOS нужен как второй production runtime.

Здесь должны работать:

- Bluetooth
- HealthKit
- Background App Refresh
- local notifications

Что уже есть:

- iOS target
- documented flow для Redmi Watch 5 / Mi Fitness

Что ещё не сделано:

- real HealthKit bridge
- real Mi Fitness sync bridge
- iOS background implementation

## Web

Web нужен как dashboard и preview shell.

Web может:

- показать summary с сервера;
- показать устройства;
- показать историю, карту и статусы;
- показать, какие функции недоступны в браузере.

Web не должен обещать:

- BLE pairing
- Health Connect
- HealthKit
- root/internal collectors
- background reboot logic

## Что показать в web UI

Нужен явный баннер:

- эта функция недоступна в web;
- для подключения часов открой Android или iPhone;
- в web доступны только серверные данные и просмотр.

## Текущее замечание по коду

Сейчас `kIsWeb` мапится на Android debug profile.

Это удобно для preview, но позже надо развести:

- `web preview mode`
- `real android runtime`

