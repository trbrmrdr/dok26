# Haylou Watch Notes

Пока подтверждено только семейство `Haylou` через приложение `Haylou Fun`.

Что уже видно по телефону:

- это BLE-устройство;
- app `Haylou Fun` использует:
  - BLE scanning;
  - GATT client connection;
  - background/service components;
  - companion device service;
  - notification listener;
- на телефоне нет собственного датчика пульса, значит heart rate должен поступать извне.

Что это практически означает:

- часы почти наверняка синкают шаги, пульс, сон и статусы в app;
- app является главным техническим шлюзом;
- для reverse engineering полезнее изучать app lifecycle и BLE/network activity, чем сам Android sensor layer телефона.

