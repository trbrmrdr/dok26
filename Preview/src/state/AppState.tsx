import React, { createContext, ReactNode, useContext, useEffect, useMemo, useRef, useState } from "react";
import { syncPreviewStateToServer } from "../services/serverSync";

type FlashTone = "info" | "success" | "danger";

type FlashMessage = {
  tone: FlashTone;
  text: string;
};

type ServerSyncStatus = {
  available: boolean;
  label: string;
};

type AlertState = "new" | "acked";

type WardAlert = {
  id: string;
  title: string;
  message: string;
  severity: "warn" | "critical";
  status: AlertState;
  triggeredAt: string;
};

type Ward = {
  id: string;
  name: string;
  age: number;
  relation: string;
  locationLabel: string;
  locationAge: string;
  online: boolean;
  lastPulse: number;
  spo2: number;
  batteryPct: number;
  syncAge: string;
  note: string;
  diagnosis: string;
  medicines: string;
  allergies: string;
  doctor: string;
  doctorPhone: string;
  emergencyNote: string;
  permissions: {
    vitals: boolean;
    location: boolean;
    alerts: boolean;
  };
  pulseHistory: number[];
  alerts: WardAlert[];
};

type ControlForm = {
  fullName: string;
  phone: string;
  watchModel: string;
  sourceType: string;
  emergencyContact: string;
  emergencyPhone: string;
  medicalNote: string;
};

type TrustForm = {
  fullName: string;
  relationType: string;
  channel: string;
  phone: string;
  email: string;
  canViewLocation: boolean;
  canReceiveAlerts: boolean;
  canCall: boolean;
};

type SettingsState = {
  pushEnabled: boolean;
  telegramFallback: boolean;
  geofenceAlerts: boolean;
  weeklyDigest: boolean;
};

type AppStateContextValue = {
  controlForm: ControlForm;
  trustForm: TrustForm;
  settings: SettingsState;
  wards: Ward[];
  selectedWard: Ward;
  flash: FlashMessage | null;
  serverSyncStatus: ServerSyncStatus;
  updateControlForm: (patch: Partial<ControlForm>) => void;
  updateTrustForm: (patch: Partial<TrustForm>) => void;
  toggleSetting: (key: keyof SettingsState) => void;
  selectWard: (wardId: string) => void;
  saveBranch: (branch: "control" | "trust") => void;
  triggerSos: () => void;
  acknowledgeAlert: (wardId: string, alertId?: string) => void;
  refreshWard: (wardId: string) => void;
  addDemoWard: () => void;
  toggleWardPermission: (wardId: string, permission: keyof Ward["permissions"]) => void;
};

const initialWards: Ward[] = [
  {
    id: "ward-1",
    name: "Иванов Иван Иванович",
    age: 14,
    relation: "сын",
    locationLabel: "Проспект Мира, 12",
    locationAge: "2 мин назад",
    online: true,
    lastPulse: 78,
    spo2: 97,
    batteryPct: 62,
    syncAge: "12 сек назад",
    note: "Маршрут стабилен, тревог нет",
    diagnosis: "Наблюдение после синкопальных эпизодов",
    medicines: "Магний по схеме, контроль после нагрузки",
    allergies: "Не указаны",
    doctor: "Доктор Смирнов",
    doctorPhone: "+7 999 111-22-33",
    emergencyNote: "При тревоге сначала звонок родителю, затем врачу.",
    permissions: {
      vitals: true,
      location: true,
      alerts: true,
    },
    pulseHistory: [74, 76, 79, 81, 78, 80, 78],
    alerts: [
      {
        id: "alert-1",
        title: "Ночной выход из геозоны",
        message: "Маршрут отклонился от привычного на 600 метров.",
        severity: "warn",
        status: "acked",
        triggeredAt: "вчера · 23:18",
      },
    ],
  },
  {
    id: "ward-2",
    name: "Максимов Максим Максимович",
    age: 67,
    relation: "подопечный",
    locationLabel: "Парк Горького",
    locationAge: "5 мин назад",
    online: true,
    lastPulse: 84,
    spo2: 95,
    batteryPct: 54,
    syncAge: "1 мин назад",
    note: "Ночная прогулка, геозона активна",
    diagnosis: "Контроль пульса при длительных прогулках",
    medicines: "Бета-блокатор утром",
    allergies: "Пенициллин",
    doctor: "Кардиолог Кузнецов",
    doctorPhone: "+7 999 444-55-66",
    emergencyNote: "Если pulse > 110 дольше 7 минут, создавать critical alert.",
    permissions: {
      vitals: true,
      location: true,
      alerts: true,
    },
    pulseHistory: [82, 83, 85, 84, 82, 83, 84],
    alerts: [],
  },
  {
    id: "ward-3",
    name: "Петров Петр Петрович",
    age: 72,
    relation: "пациент",
    locationLabel: "Нет свежих координат",
    locationAge: "14 мин назад",
    online: false,
    lastPulse: 73,
    spo2: 96,
    batteryPct: 18,
    syncAge: "14 мин назад",
    note: "Нужна проверка устройства",
    diagnosis: "Контроль после выписки",
    medicines: "Терапия по назначению врача",
    allergies: "Не указаны",
    doctor: "Доктор Астахова",
    doctorPhone: "+7 999 777-88-99",
    emergencyNote: "Если устройство offline > 15 минут, уведомлять опекуна.",
    permissions: {
      vitals: true,
      location: false,
      alerts: true,
    },
    pulseHistory: [72, 73, 74, 73, 72, 74, 73],
    alerts: [
      {
        id: "alert-2",
        title: "Устройство offline",
        message: "Последняя синхронизация была более 10 минут назад.",
        severity: "warn",
        status: "new",
        triggeredAt: "сегодня · 09:14",
      },
    ],
  },
];

const initialControlForm: ControlForm = {
  fullName: "Иванов Иван Иванович",
  phone: "+7 999 123-45-67",
  watchModel: "Apple Watch Series 9",
  sourceType: "healthkit",
  emergencyContact: "Марина Иванова",
  emergencyPhone: "+7 999 765-43-21",
  medicalNote: "В тревоге отправлять pulse, battery и последнюю точку на сервер.",
};

const initialTrustForm: TrustForm = {
  fullName: "Марина Иванова",
  relationType: "parent",
  channel: "push_telegram",
  phone: "+7 999 765-43-21",
  email: "marina@example.com",
  canViewLocation: true,
  canReceiveAlerts: true,
  canCall: true,
};

const initialSettings: SettingsState = {
  pushEnabled: true,
  telegramFallback: true,
  geofenceAlerts: true,
  weeklyDigest: false,
};

const AppStateContext = createContext<AppStateContextValue | null>(null);

function createFlash(text: string, tone: FlashTone = "success"): FlashMessage {
  return { text, tone };
}

export function AppStateProvider({ children }: { children: ReactNode }) {
  const [controlForm, setControlForm] = useState(initialControlForm);
  const [trustForm, setTrustForm] = useState(initialTrustForm);
  const [settings, setSettings] = useState(initialSettings);
  const [wards, setWards] = useState(initialWards);
  const [selectedWardId, setSelectedWardId] = useState(initialWards[0].id);
  const [flash, setFlash] = useState<FlashMessage | null>(null);
  const [serverSyncStatus, setServerSyncStatus] = useState<ServerSyncStatus>({
    available: true,
    label: "",
  });
  const flashTimerRef = useRef<number | null>(null);
  const serverSyncTimerRef = useRef<number | null>(null);

  useEffect(() => {
    if (!flash) {
      return undefined;
    }

    if (flashTimerRef.current) {
      window.clearTimeout(flashTimerRef.current);
    }

    flashTimerRef.current = window.setTimeout(() => {
      setFlash(null);
      flashTimerRef.current = null;
    }, 2600);

    return () => {
      if (flashTimerRef.current) {
        window.clearTimeout(flashTimerRef.current);
        flashTimerRef.current = null;
      }
    };
  }, [flash]);

  useEffect(() => {
    if (serverSyncTimerRef.current) {
      window.clearTimeout(serverSyncTimerRef.current);
    }

    serverSyncTimerRef.current = window.setTimeout(() => {
      void syncPreviewStateToServer({
        controlForm,
        trustForm,
        settings,
        wards,
        selectedWardId,
      }).then((result) => {
        if (result.status === "ok") {
          setServerSyncStatus({ available: true, label: "" });
          return;
        }
        if (result.status === "failed") {
          setServerSyncStatus({
            available: false,
            label: "Сервер недоступен",
          });
        }
      });
      serverSyncTimerRef.current = null;
    }, 900);

    return () => {
      if (serverSyncTimerRef.current) {
        window.clearTimeout(serverSyncTimerRef.current);
        serverSyncTimerRef.current = null;
      }
    };
  }, [controlForm, trustForm, settings, wards, selectedWardId]);

  const selectedWard = useMemo(() => {
    return wards.find((ward) => ward.id === selectedWardId) || wards[0];
  }, [wards, selectedWardId]);

  const updateControlForm = (patch: Partial<ControlForm>) => {
    setControlForm((current) => ({ ...current, ...patch }));
  };

  const updateTrustForm = (patch: Partial<TrustForm>) => {
    setTrustForm((current) => ({ ...current, ...patch }));
  };

  const toggleSetting = (key: keyof SettingsState) => {
    setSettings((current) => {
      const next = { ...current, [key]: !current[key] };
      setFlash(createFlash("Настройки приложения обновлены."));
      return next;
    });
  };

  const saveBranch = (branch: "control" | "trust") => {
    setFlash(
      createFlash(
        branch === "control"
          ? "Профиль устройства сохранён в черновик."
          : "Права доверенного лица сохранены в черновик.",
      ),
    );
  };

  const selectWard = (wardId: string) => {
    setSelectedWardId(wardId);
  };

  const triggerSos = () => {
    setWards((current) =>
      current.map((ward) => {
        if (ward.id !== selectedWardId) {
          return ward;
        }

        return {
          ...ward,
          online: true,
          syncAge: "только что",
          locationAge: "только что",
          alerts: [
            {
              id: `alert-sos-${Date.now()}`,
              title: "SOS сигнал отправлен",
              message: `Сформирован тревожный пакет: ${ward.lastPulse} bpm, battery ${ward.batteryPct}%, ${ward.locationLabel}.`,
              severity: "critical",
              status: "new",
              triggeredAt: "сейчас",
            },
            ...ward.alerts,
          ],
        };
      }),
    );
    setFlash(createFlash("SOS отправлен доверенным лицам и на сервер.", "danger"));
  };

  const acknowledgeAlert = (wardId: string, alertId?: string) => {
    setWards((current) =>
      current.map((ward) => {
        if (ward.id !== wardId) {
          return ward;
        }

        return {
          ...ward,
          alerts: ward.alerts.map((alert, index) => {
            if (alertId ? alert.id === alertId : index === 0) {
              return { ...alert, status: "acked" };
            }
            return alert;
          }),
        };
      }),
    );
    setFlash(createFlash("Тревога подтверждена."));
  };

  const refreshWard = (wardId: string) => {
    setWards((current) =>
      current.map((ward) => {
        if (ward.id !== wardId) {
          return ward;
        }

        const nextPulse = ward.lastPulse + (Math.random() > 0.5 ? 2 : -2);
        const nextHistory = [...ward.pulseHistory.slice(1), nextPulse];
        return {
          ...ward,
          online: true,
          lastPulse: nextPulse,
          batteryPct: Math.max(12, ward.batteryPct - 1),
          syncAge: "сейчас",
          locationAge: "1 мин назад",
          pulseHistory: nextHistory,
          note: "Синхронизация выполнена, значения обновлены из mock bridge.",
        };
      }),
    );
    setFlash(createFlash("Mock sync завершён."));
  };

  const addDemoWard = () => {
    const nextId = `ward-${Date.now()}`;
    const nextWard: Ward = {
      id: nextId,
      name: "Соколова Анна Сергеевна",
      age: 11,
      relation: "дочь",
      locationLabel: "Школа № 57",
      locationAge: "4 мин назад",
      online: true,
      lastPulse: 88,
      spo2: 98,
      batteryPct: 71,
      syncAge: "34 сек назад",
      note: "Новая тестовая связь добавлена в список.",
      diagnosis: "Без специальных показаний",
      medicines: "Нет постоянного приёма",
      allergies: "Орехи",
      doctor: "Педиатр Орлова",
      doctorPhone: "+7 999 222-11-44",
      emergencyNote: "При тревоге сначала уведомить родителя.",
      permissions: {
        vitals: true,
        location: true,
        alerts: true,
      },
      pulseHistory: [86, 88, 87, 89, 88, 87, 88],
      alerts: [],
    };

    setWards((current) => [nextWard, ...current]);
    setSelectedWardId(nextId);
    setFlash(createFlash("Тестовый профиль добавлен."));
  };

  const toggleWardPermission = (wardId: string, permission: keyof Ward["permissions"]) => {
    setWards((current) =>
      current.map((ward) => {
        if (ward.id !== wardId) {
          return ward;
        }

        return {
          ...ward,
          permissions: {
            ...ward.permissions,
            [permission]: !ward.permissions[permission],
          },
        };
      }),
    );
    setFlash(createFlash("Права доступа обновлены."));
  };

  const value: AppStateContextValue = {
    controlForm,
    trustForm,
    settings,
    wards,
    selectedWard,
    flash,
    serverSyncStatus,
    updateControlForm,
    updateTrustForm,
    toggleSetting,
    selectWard,
    saveBranch,
    triggerSos,
    acknowledgeAlert,
    refreshWard,
    addDemoWard,
    toggleWardPermission,
  };

  return <AppStateContext.Provider value={value}>{children}</AppStateContext.Provider>;
}

export function useAppState() {
  const context = useContext(AppStateContext);
  if (!context) {
    throw new Error("useAppState must be used within AppStateProvider");
  }
  return context;
}
