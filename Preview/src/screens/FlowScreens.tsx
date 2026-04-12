import React from "react";
import { useNavigate } from "react-router-dom";
import AppShell from "../components/AppShell";
import {
  ActionButton,
  ActionLink,
  Metric,
  Panel,
  SelectField,
  StatusBadge,
  TextAreaField,
  TextField,
  ToggleRow,
} from "../components/Ui";
import { useAppState } from "../state/AppState";

type Branch = "control" | "trust";

type ConsentScreenProps = {
  branch: Branch;
  nextTo: string;
  title: string;
  subtitle: string;
};

type SetupScreenProps = {
  branch: Branch;
  nextTo: string;
  title: string;
  subtitle: string;
};

function branchMeta(branch: Branch) {
  if (branch === "control") {
    return {
      accent: "control" as const,
      step: "1 / 4",
      kicker: "роль носителя",
      bullets: [
        "Носимое устройство даёт pulse, статус связи, battery и тревожную геопозицию.",
        "Вся реальная синхронизация пойдёт через native bridge, а React уже показывает готовую продуктовую логику.",
        "Доступ к данным контролируется связями доверия, а не только экраном настройки.",
      ],
    };
  }

  return {
    accent: "trust" as const,
    step: "1 / 3",
    kicker: "роль доверенного лица",
    bullets: [
      "Доверенное лицо видит последние vitals, карту, тревоги и карточку человека.",
      "Все тревоги подтверждаются на сервере, а не просто пропадают после нажатия.",
      "На первом этапе интерфейс должен быть понятным даже без обучения.",
    ],
  };
}

export function HomeScreen() {
  const { wards, selectedWard } = useAppState();

  return (
    <AppShell
      step="Старт"
      kicker="mobile mock app"
      title="Приложение наблюдения, а не лендинг"
      subtitle="Текущий React теперь работает как mobile-style mock: с реальными переходами, интерактивными действиями и тестовыми данными."
    >
      <div className="stack">
        <Panel tone="soft" eyebrow="две роли" title="Кто входит в систему">
          <div className="choice-grid choice-grid--mobile">
            <ActionLink to="/1">Контроль</ActionLink>
            <ActionLink to="/2" tone="secondary">
              Доверие
            </ActionLink>
          </div>
          <div className="micro-copy">
            <span>Активных профилей: {wards.length}</span>
            <span>Текущий фокус: {selectedWard.name}</span>
          </div>
        </Panel>

        <div className="metrics-grid metrics-grid--app">
          <Metric label="Последний pulse" value={`${selectedWard.lastPulse} bpm`} note={selectedWard.syncAge} />
          <Metric label="SpO2" value={`${selectedWard.spo2}%`} note={selectedWard.locationLabel} />
        </div>

        <Panel
          eyebrow="что уже работает"
          title="Логика flow сохранена, но интерфейс теперь ведёт себя как приложение"
          body="Каждая кнопка работает, все поля заполнены тестовыми данными, экраны читаются как app-flow для Android/iOS."
        >
          <div className="inline-actions">
            <ActionLink to="/6">Открыть список людей</ActionLink>
            <ActionLink to="/5" tone="secondary">
              Проверить SOS flow
            </ActionLink>
          </div>
        </Panel>
      </div>
    </AppShell>
  );
}

export function ConsentScreen({ branch, nextTo, title, subtitle }: ConsentScreenProps) {
  const navigate = useNavigate();
  const meta = branchMeta(branch);

  return (
    <AppShell
      branch={meta.accent}
      step={meta.step}
      kicker={meta.kicker}
      title={title}
      subtitle={subtitle}
      backTo="/"
    >
      <div className="stack">
        <Panel eyebrow="согласие" title="Что пользователь подтверждает">
          <div className="bullet-list">
            {meta.bullets.map((item) => (
              <div key={item} className="bullet-list__item">
                <span className="bullet-list__dot" />
                <span>{item}</span>
              </div>
            ))}
          </div>
        </Panel>

        <Panel
          tone="accent"
          eyebrow="контур MVP"
          title="Без ложных обещаний"
          body="Это приложение про сигнал, наблюдение и координацию. Оно не подменяет врача и не делает медицинское заключение."
        />

        <div className="inline-actions">
          <ActionButton onClick={() => navigate(nextTo)}>Принять и продолжить</ActionButton>
          <ActionLink to="/" tone="ghost">
            Вернуться
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function SetupScreen({ branch, nextTo, title, subtitle }: SetupScreenProps) {
  const navigate = useNavigate();
  const { controlForm, trustForm, updateControlForm, updateTrustForm, saveBranch } = useAppState();
  const meta = branchMeta(branch);

  const saveAndContinue = () => {
    saveBranch(branch);
    navigate(nextTo);
  };

  return (
    <AppShell
      branch={meta.accent}
      step={branch === "control" ? "2 / 4" : "2 / 3"}
      kicker={branch === "control" ? "подключение устройства" : "доступ доверенного лица"}
      title={title}
      subtitle={subtitle}
      backTo={branch === "control" ? "/1" : "/2"}
    >
      <div className="stack">
        {branch === "control" ? (
          <Panel eyebrow="данные носителя" title="Тестовые поля уже заполнены">
            <div className="form-grid">
              <TextField
                label="ФИО"
                value={controlForm.fullName}
                onChange={(event) => updateControlForm({ fullName: event.target.value })}
              />
              <TextField
                label="Телефон"
                value={controlForm.phone}
                onChange={(event) => updateControlForm({ phone: event.target.value })}
              />
              <TextField
                label="Модель часов"
                value={controlForm.watchModel}
                onChange={(event) => updateControlForm({ watchModel: event.target.value })}
                hint="Например: Apple Watch, Galaxy Watch, Garmin."
              />
              <SelectField
                label="Источник данных"
                value={controlForm.sourceType}
                onChange={(event) => updateControlForm({ sourceType: event.target.value })}
                options={[
                  { value: "healthkit", label: "HealthKit bridge" },
                  { value: "health_connect", label: "Health Connect bridge" },
                  { value: "vendor_cloud", label: "Vendor cloud bridge" },
                ]}
              />
              <TextField
                label="Экстренный контакт"
                value={controlForm.emergencyContact}
                onChange={(event) => updateControlForm({ emergencyContact: event.target.value })}
              />
              <TextField
                label="Телефон контакта"
                value={controlForm.emergencyPhone}
                onChange={(event) => updateControlForm({ emergencyPhone: event.target.value })}
              />
              <TextAreaField
                label="Комментарий для тревоги"
                value={controlForm.medicalNote}
                onChange={(event) => updateControlForm({ medicalNote: event.target.value })}
                rows={4}
              />
            </div>
          </Panel>
        ) : (
          <Panel eyebrow="данные доверенного лица" title="Права и канал уведомлений">
            <div className="form-grid">
              <TextField
                label="ФИО"
                value={trustForm.fullName}
                onChange={(event) => updateTrustForm({ fullName: event.target.value })}
              />
              <TextField
                label="Телефон"
                value={trustForm.phone}
                onChange={(event) => updateTrustForm({ phone: event.target.value })}
              />
              <TextField
                label="Email"
                value={trustForm.email}
                onChange={(event) => updateTrustForm({ email: event.target.value })}
              />
              <SelectField
                label="Тип связи"
                value={trustForm.relationType}
                onChange={(event) => updateTrustForm({ relationType: event.target.value })}
                options={[
                  { value: "parent", label: "Родитель" },
                  { value: "doctor", label: "Врач" },
                  { value: "guardian", label: "Опекун" },
                  { value: "trusted", label: "Доверенное лицо" },
                ]}
              />
              <SelectField
                label="Канал уведомлений"
                value={trustForm.channel}
                onChange={(event) => updateTrustForm({ channel: event.target.value })}
                options={[
                  { value: "push_telegram", label: "Push + Telegram fallback" },
                  { value: "push_only", label: "Push only" },
                  { value: "sms_backup", label: "Push + SMS backup" },
                ]}
              />
            </div>

            <div className="toggle-stack">
              <ToggleRow
                label="Показывать локацию"
                checked={trustForm.canViewLocation}
                onChange={(value) => updateTrustForm({ canViewLocation: value })}
              />
              <ToggleRow
                label="Получать тревоги"
                checked={trustForm.canReceiveAlerts}
                onChange={(value) => updateTrustForm({ canReceiveAlerts: value })}
              />
              <ToggleRow
                label="Разрешить быстрый звонок"
                checked={trustForm.canCall}
                onChange={(value) => updateTrustForm({ canCall: value })}
              />
            </div>
          </Panel>
        )}

        <div className="inline-actions">
          <ActionButton onClick={saveAndContinue}>Сохранить и продолжить</ActionButton>
          <ActionButton tone="secondary" onClick={() => saveBranch(branch)}>
            Сохранить черновик
          </ActionButton>
        </div>
      </div>
    </AppShell>
  );
}

export function SosScreen() {
  const { selectedWard, triggerSos } = useAppState();

  const activeAlert = selectedWard.alerts[0];

  return (
    <AppShell
      branch="signal"
      step="Экстренно"
      kicker="sos action"
      title="Экстренный сценарий уже интерактивен"
      subtitle="Кнопка SOS теперь реально меняет состояние mock-приложения: создаёт alert и показывает обновлённый статус."
      backTo="/6"
    >
      <div className="stack">
        <Panel tone="danger" eyebrow="большое действие" title="Одна кнопка на весь экран">
          <button type="button" className="sos-button" onClick={triggerSos}>
            SOS
          </button>
          <div className="sos-grid">
            <div className="sos-grid__item">
              <strong>Pulse snapshot</strong>
              <p>{selectedWard.lastPulse} bpm, SpO2 {selectedWard.spo2}%.</p>
            </div>
            <div className="sos-grid__item">
              <strong>Геоданные</strong>
              <p>{selectedWard.locationLabel}, {selectedWard.locationAge}.</p>
            </div>
            <div className="sos-grid__item">
              <strong>Получатели</strong>
              <p>Родитель, врач и серверная лента тревог.</p>
            </div>
          </div>
        </Panel>

        <Panel eyebrow="последний alert" title={activeAlert?.title || "Тревог пока нет"}>
          <div className="alert-card">
            <div className="alert-card__row">
              <StatusBadge tone={activeAlert?.severity === "critical" ? "critical" : "warn"}>
                {activeAlert?.severity === "critical" ? "critical" : "warn"}
              </StatusBadge>
              <span>{activeAlert?.triggeredAt || "—"}</span>
            </div>
            <p>{activeAlert?.message || "Нажми SOS, чтобы увидеть работу mock-сценария."}</p>
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionLink to="/7">Открыть мониторинг</ActionLink>
          <ActionLink to="/6" tone="secondary">
            Вернуться к списку
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function WardsScreen() {
  const navigate = useNavigate();
  const { wards, selectedWard, selectWard, addDemoWard } = useAppState();

  const openWard = (wardId: string) => {
    selectWard(wardId);
    navigate("/7");
  };

  return (
    <AppShell
      branch="trust"
      step="Люди"
      kicker="wards list"
      title="Список людей работает как экран приложения"
      subtitle="Карточки кликабельны, статус обновляется, новый тестовый профиль добавляется в один тап."
      backTo="/"
    >
      <div className="stack">
        <div className="metrics-grid metrics-grid--app">
          <Metric label="Всего профилей" value={String(wards.length)} note="активные связи" />
          <Metric
            label="Текущий фокус"
            value={`${selectedWard.lastPulse} bpm`}
            note={`${selectedWard.name} · ${selectedWard.syncAge}`}
          />
        </div>

        <Panel eyebrow="наблюдение" title="Активные профили">
          <div className="person-list">
            {wards.map((ward) => {
              const latestAlert = ward.alerts.find((alert) => alert.status === "new");
              return (
                <button key={ward.id} type="button" className="person-card person-card--button" onClick={() => openWard(ward.id)}>
                  <div className="person-card__row">
                    <div>
                      <strong>{ward.name}</strong>
                      <p>{ward.relation} · {ward.note}</p>
                    </div>
                    <StatusBadge tone={latestAlert ? "critical" : ward.online ? "online" : "warn"}>
                      {latestAlert ? "alert" : ward.online ? "online" : "offline"}
                    </StatusBadge>
                  </div>
                  <div className="person-card__meta">
                    <span>{ward.lastPulse} bpm</span>
                    <span>{ward.syncAge}</span>
                    <span>{ward.batteryPct}%</span>
                  </div>
                </button>
              );
            })}
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionButton onClick={addDemoWard}>Добавить тестовый профиль</ActionButton>
          <ActionLink to="/8" tone="secondary">
            Карточка человека
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function MonitorScreen() {
  const { selectedWard, acknowledgeAlert, refreshWard } = useAppState();

  const latestAlert = selectedWard.alerts.find((alert) => alert.status === "new");

  return (
    <AppShell
      branch="trust"
      step="Мониторинг"
      kicker="live summary"
      title={selectedWard.name}
      subtitle="Экран собран как мобильная карточка наблюдения: vitals, локация, тревоги и быстрые действия в одном потоке."
      backTo="/6"
    >
      <div className="stack">
        <Panel tone="soft" eyebrow="текущее состояние" title={`${selectedWard.relation} · ${selectedWard.age} лет`}>
          <div className="metrics-grid metrics-grid--monitor">
            <Metric label="Pulse" value={`${selectedWard.lastPulse} bpm`} note={selectedWard.syncAge} />
            <Metric label="SpO2" value={`${selectedWard.spo2}%`} note="по последнему sync" />
            <Metric label="Battery" value={`${selectedWard.batteryPct}%`} note={selectedWard.online ? "устройство онлайн" : "нужна проверка"} />
          </div>
        </Panel>

        <Panel eyebrow="тренд" title="Последние измерения">
          <div className="trend-card">
            {selectedWard.pulseHistory.map((value, index) => (
              <div key={`${value}-${index}`} className="trend-card__point">
                <span style={{ height: `${32 + (value - 70) * 3}px` }} />
                <small>{value}</small>
              </div>
            ))}
          </div>
        </Panel>

        <Panel eyebrow="карта" title={selectedWard.locationLabel} body={`Последняя точка: ${selectedWard.locationAge}`}>
          <div className="map-preview">
            <div className="map-preview__marker map-preview__marker--start" />
            <div className="map-preview__path" />
            <div className="map-preview__marker map-preview__marker--current" />
          </div>
        </Panel>

        <Panel tone={latestAlert ? "danger" : "default"} eyebrow="тревоги" title={latestAlert ? latestAlert.title : "Критических тревог нет"}>
          <div className="alert-card">
            <div className="alert-card__row">
              <StatusBadge tone={latestAlert ? (latestAlert.severity === "critical" ? "critical" : "warn") : "online"}>
                {latestAlert ? latestAlert.severity : "stable"}
              </StatusBadge>
              <span>{latestAlert?.triggeredAt || "сейчас спокойно"}</span>
            </div>
            <p>{latestAlert?.message || "Последние данные в пределах ожидаемого диапазона."}</p>
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionButton onClick={() => refreshWard(selectedWard.id)}>Обновить sync</ActionButton>
          <ActionButton tone="secondary" onClick={() => acknowledgeAlert(selectedWard.id)} disabled={!latestAlert}>
            Подтвердить alert
          </ActionButton>
          <ActionLink to="/8" tone="ghost">
            Открыть карточку
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function MedicalCardScreen() {
  const { selectedWard, toggleWardPermission } = useAppState();

  return (
    <AppShell
      branch="trust"
      step="Карточка"
      kicker="medical card"
      title="Карточка человека"
      subtitle="Нужные поля уже заполнены тестовыми данными, а переключатели доступа реально меняют состояние mock-приложения."
      backTo="/7"
    >
      <div className="stack">
        <Panel eyebrow="медицинский контекст" title={selectedWard.name}>
          <div className="detail-list">
            <div className="detail-list__row">
              <span>Диагноз</span>
              <strong>{selectedWard.diagnosis}</strong>
            </div>
            <div className="detail-list__row">
              <span>Лекарства</span>
              <strong>{selectedWard.medicines}</strong>
            </div>
            <div className="detail-list__row">
              <span>Аллергии</span>
              <strong>{selectedWard.allergies}</strong>
            </div>
            <div className="detail-list__row">
              <span>Доктор</span>
              <strong>{selectedWard.doctor} · {selectedWard.doctorPhone}</strong>
            </div>
          </div>
        </Panel>

        <Panel tone="soft" eyebrow="права доверия" title="Что сейчас видно доверенному лицу">
          <div className="toggle-stack">
            <ToggleRow
              label="Vitals"
              checked={selectedWard.permissions.vitals}
              onChange={() => toggleWardPermission(selectedWard.id, "vitals")}
            />
            <ToggleRow
              label="Location"
              checked={selectedWard.permissions.location}
              onChange={() => toggleWardPermission(selectedWard.id, "location")}
            />
            <ToggleRow
              label="Alerts"
              checked={selectedWard.permissions.alerts}
              onChange={() => toggleWardPermission(selectedWard.id, "alerts")}
            />
          </div>
        </Panel>

        <Panel eyebrow="экстренная заметка" title="Что увидит доверенное лицо при тревоге" body={selectedWard.emergencyNote} />

        <div className="inline-actions">
          <ActionLink to="/9">Открыть профиль приложения</ActionLink>
          <ActionLink to="/6" tone="secondary">
            Вернуться к списку
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function ProfileScreen() {
  const { settings, toggleSetting, trustForm, controlForm } = useAppState();

  return (
    <AppShell
      branch="neutral"
      step="Профиль"
      kicker="app settings"
      title="Настройки приложения и связей"
      subtitle="Этот экран уже выглядит как settings screen, а не как страница сайта: тумблеры, каналы уведомлений и текущая связка устройства."
      backTo="/6"
    >
      <div className="stack">
        <Panel eyebrow="носитель" title={controlForm.fullName} body={`${controlForm.watchModel} · ${controlForm.sourceType}`}>
          <div className="micro-copy micro-copy--column">
            <span>{controlForm.phone}</span>
            <span>Экстренный контакт: {controlForm.emergencyContact} · {controlForm.emergencyPhone}</span>
          </div>
        </Panel>

        <Panel tone="soft" eyebrow="доверенное лицо" title={trustForm.fullName} body={`${trustForm.relationType} · ${trustForm.channel}`}>
          <div className="micro-copy micro-copy--column">
            <span>{trustForm.phone}</span>
            <span>{trustForm.email}</span>
          </div>
        </Panel>

        <Panel eyebrow="настройки приложения" title="Базовые toggles">
          <div className="toggle-stack">
            <ToggleRow
              label="Push notifications"
              checked={settings.pushEnabled}
              onChange={() => toggleSetting("pushEnabled")}
            />
            <ToggleRow
              label="Telegram fallback"
              checked={settings.telegramFallback}
              onChange={() => toggleSetting("telegramFallback")}
            />
            <ToggleRow
              label="Geofence alerts"
              checked={settings.geofenceAlerts}
              onChange={() => toggleSetting("geofenceAlerts")}
            />
            <ToggleRow
              label="Weekly digest"
              checked={settings.weeklyDigest}
              onChange={() => toggleSetting("weeklyDigest")}
            />
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionLink to="/">На старт</ActionLink>
          <ActionLink to="/5" tone="secondary">
            Проверить SOS
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

