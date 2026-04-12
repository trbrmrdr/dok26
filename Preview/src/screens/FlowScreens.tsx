import React from "react";
import { Link } from "react-router-dom";
import AppShell from "../components/AppShell";
import { ActionLink, Metric, Panel, StatusBadge } from "../components/Ui";

type Branch = "control" | "trust";

const wards = [
  {
    id: "ward-1",
    name: "Иванов Иван",
    status: "online",
    pulse: "78 bpm",
    sync: "12 сек назад",
    battery: "62%",
    note: "Маршрут стабилен, тревог нет",
  },
  {
    id: "ward-2",
    name: "Максимов Максим",
    status: "online",
    pulse: "84 bpm",
    sync: "1 мин назад",
    battery: "54%",
    note: "Ночная прогулка, геозона активна",
  },
  {
    id: "ward-3",
    name: "Петров Петр",
    status: "warn",
    pulse: "нет новых данных",
    sync: "14 мин назад",
    battery: "18%",
    note: "Нужна проверка устройства",
  },
];

const pulseTrend = ["74", "76", "79", "81", "78", "80", "78"];

function branchCopy(branch: Branch) {
  if (branch === "control") {
    return {
      kicker: "ветка контроля",
      accent: "control" as const,
      bullets: [
        "Передаются только базовые сигналы: пульс, статус связи, локация по тревоге.",
        "Точка синхронизации будет жить в mobile bridge, а web показывает уже нормализованные данные.",
        "Любой доступ можно отключить без удаления профиля.",
      ],
      fields: [
        "ФИО человека",
        "Номер телефона",
        "Модель часов или браслета",
        "Экстренный контакт",
      ],
      sources: ["Apple Health / HealthKit", "Wear OS / Health Connect", "Vendor cloud API"],
    };
  }

  return {
    kicker: "ветка доверия",
    accent: "trust" as const,
    bullets: [
      "Доверенное лицо получает только нужный уровень доступа: vitals, локация, тревоги.",
      "История событий и подтверждение тревог хранятся на сервере, а не только в интерфейсе.",
      "Список наблюдаемых людей должен быть читаемым и спокойным, без визуального шума.",
    ],
    fields: [
      "ФИО доверенного лица",
      "Канал уведомлений",
      "Тип связи: родитель, врач, опекун",
      "Зоны ответственности и права",
    ],
    sources: ["Push-уведомления", "Telegram fallback", "Сводка по последним событиям"],
  };
}

export function HomeScreen() {
  return (
    <AppShell
      step="Старт"
      kicker="watch guard / react shell"
      title="Спокойный интерфейс наблюдения вместо кислотного макета"
      subtitle="Тот же flow сохранён, но визуально это уже app-first заготовка под web и будущую мобильную адаптацию."
    >
      <div className="screen-grid">
        <Panel
          tone="soft"
          eyebrow="две роли"
          title="Один человек носит устройство, другой получает сигналы и реагирует"
          body="Дальше ветки расходятся, но визуальная система остаётся общей: мягкие поверхности, ясные статусы и акцент на действиях."
        >
          <div className="choice-grid">
            <Link to="/1" className="choice-card choice-card--control">
              <span className="choice-card__eyebrow">Контроль</span>
              <strong>Носимое устройство и базовые vitals</strong>
              <p>Подключение часов, разрешения и экстренный сценарий.</p>
            </Link>
            <Link to="/2" className="choice-card choice-card--trust">
              <span className="choice-card__eyebrow">Доверие</span>
              <strong>Наблюдение, карта и уведомления</strong>
              <p>Доступ доверенного лица, лента событий и статусы.</p>
            </Link>
          </div>
        </Panel>

        <div className="metrics-grid">
          <Metric label="Что важно" value="Pulse + sync age" note="не сырой шум, а понятный статус" />
          <Metric label="Тревога" value="SOS + geodata" note="мгновенная отправка на сервер" />
          <Metric label="Карточка" value="Лекарства и заметки" note="всегда рядом с текущими vitals" />
        </div>

        <Panel
          eyebrow="дизайн-направление"
          title="Минимум декоративного шума, максимум читаемости"
          body="Базовая палитра построена на тёплых нейтралях, графитовом тексте и приглушённых акцентах. Это ближе к продукту про доверие и безопасность, чем яркие кислотные карточки."
        >
          <div className="inline-actions">
            <ActionLink to="/1">Открыть ветку контроля</ActionLink>
            <ActionLink to="/2" tone="secondary">
              Открыть ветку доверия
            </ActionLink>
          </div>
        </Panel>
      </div>
    </AppShell>
  );
}

type ConsentScreenProps = {
  branch: Branch;
  nextTo: string;
  title: string;
  subtitle: string;
};

export function ConsentScreen({ branch, nextTo, title, subtitle }: ConsentScreenProps) {
  const copy = branchCopy(branch);

  return (
    <AppShell
      branch={copy.accent}
      step={branch === "control" ? "1 / 4" : "1 / 3"}
      kicker={copy.kicker}
      title={title}
      subtitle={subtitle}
      backTo="/"
    >
      <div className="screen-grid">
        <Panel tone="default" eyebrow="базовое согласие" title="Что нужно подтвердить на старте">
          <div className="bullet-list">
            {copy.bullets.map((item) => (
              <div key={item} className="bullet-list__item">
                <span className="bullet-list__dot" />
                <span>{item}</span>
              </div>
            ))}
          </div>
        </Panel>

        <Panel
          tone="accent"
          eyebrow="mvp boundary"
          title="На первом шаге не обещаем медицину"
          body="Интерфейс должен сообщать состояние и ускорять реакцию доверенного лица. Это продукт про координацию и безопасность, а не про автоматический диагноз."
        />

        <div className="inline-actions">
          <ActionLink to={nextTo}>Принять и продолжить</ActionLink>
          <ActionLink to="/" tone="ghost">
            Вернуться к выбору роли
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

type SetupScreenProps = {
  branch: Branch;
  nextTo: string;
  title: string;
  subtitle: string;
};

export function SetupScreen({ branch, nextTo, title, subtitle }: SetupScreenProps) {
  const copy = branchCopy(branch);

  return (
    <AppShell
      branch={copy.accent}
      step={branch === "control" ? "2 / 4" : "2 / 3"}
      kicker={copy.kicker}
      title={title}
      subtitle={subtitle}
      backTo={branch === "control" ? "/1" : "/2"}
    >
      <div className="screen-grid screen-grid--split">
        <Panel eyebrow="поля формы" title="Минимальный набор для MVP">
          <div className="field-list">
            {copy.fields.map((field, index) => (
              <div key={field} className="field-list__item">
                <span className="field-list__index">0{index + 1}</span>
                <div>
                  <strong>{field}</strong>
                  <p>Компактное поле без лишней валидационной магии на первом проходе.</p>
                </div>
              </div>
            ))}
          </div>
        </Panel>

        <Panel
          tone="soft"
          eyebrow="источник данных"
          title="Как эта ветка подключится к реальным часам"
          body="Пока в React мы показываем понятный onboarding. Реальный сбор данных потом уйдёт в native bridge, но контракт сервера и смысл экранов уже закладываются здесь."
        >
          <div className="source-stack">
            {copy.sources.map((source) => (
              <div key={source} className="source-chip">
                {source}
              </div>
            ))}
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionLink to={nextTo}>Сохранить черновик</ActionLink>
          <ActionLink to="/" tone="ghost">
            На главный экран
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function SosScreen() {
  return (
    <AppShell
      branch="signal"
      step="Экстренно"
      kicker="sos / signal layer"
      title="Крупное действие без истеричной графики"
      subtitle="Тревожный сценарий должен выглядеть строго и уверенно: большая кнопка, понятные последствия и быстрые вторичные действия."
      backTo="/3"
    >
      <div className="screen-grid">
        <Panel tone="danger" eyebrow="экстренная связь" title="Одна кнопка для сигнала">
          <button type="button" className="sos-button">
            SOS
          </button>
          <div className="sos-grid">
            <div className="sos-grid__item">
              <strong>Контролёр</strong>
              <p>Пуш, звонок и отметка в общей ленте тревог.</p>
            </div>
            <div className="sos-grid__item">
              <strong>Геолокация</strong>
              <p>Последняя точка и свежесть координат уходят на сервер.</p>
            </div>
            <div className="sos-grid__item">
              <strong>Vitals snapshot</strong>
              <p>Последний пульс, батарея и статус устройства прикладываются к алерту.</p>
            </div>
          </div>
        </Panel>

        <Panel
          tone="soft"
          eyebrow="важно"
          title="Сервер должен хранить алерт как объект"
          body="Подтверждение тревоги, время срабатывания и список получателей нельзя оставлять только на фронте. Это отдельная серверная сущность."
        />

        <div className="inline-actions">
          <ActionLink to="/6">Открыть список людей</ActionLink>
          <ActionLink to="/" tone="ghost">
            Закрыть сценарий
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function WardsScreen() {
  return (
    <AppShell
      branch="trust"
      step="3 / 3"
      kicker="список наблюдения"
      title="Список людей как рабочая панель, а не как рекламный лендинг"
      subtitle="Главный экран доверенного лица должен за секунду отвечать на три вопроса: кто онлайн, когда был sync и есть ли тревога."
      backTo="/4"
    >
      <div className="screen-grid">
        <Panel eyebrow="наблюдаемые люди" title="Активные связи">
          <div className="person-list">
            {wards.map((ward) => (
              <Link to="/7" key={ward.id} className="person-card">
                <div className="person-card__row">
                  <div>
                    <strong>{ward.name}</strong>
                    <p>{ward.note}</p>
                  </div>
                  <StatusBadge tone={ward.status === "online" ? "online" : "warn"}>
                    {ward.status === "online" ? "онлайн" : "нужна проверка"}
                  </StatusBadge>
                </div>
                <div className="person-card__meta">
                  <span>{ward.pulse}</span>
                  <span>{ward.sync}</span>
                  <span>{ward.battery}</span>
                </div>
              </Link>
            ))}
          </div>
        </Panel>

        <Panel
          tone="accent"
          eyebrow="добавление"
          title="Новый человек"
          body="Следующий логический шаг здесь — инвайт, подтверждение роли и привязка устройства. Пока это отдельный сценарий, без перегруза главного списка."
        >
          <div className="inline-actions inline-actions--compact">
            <ActionLink to="/7">Открыть карточку наблюдения</ActionLink>
            <ActionLink to="/" tone="secondary">
              Начать заново
            </ActionLink>
          </div>
        </Panel>
      </div>
    </AppShell>
  );
}

export function MonitorScreen() {
  return (
    <AppShell
      branch="trust"
      step="Мониторинг"
      kicker="live summary"
      title="Одна карточка состояния для человека и доверенного лица"
      subtitle="Идея этого экрана — быстро понять, что происходит прямо сейчас: pulse, location, sync age, активные тревоги и ближайшее действие."
      backTo="/6"
    >
      <div className="screen-grid">
        <div className="metrics-grid metrics-grid--wide">
          <Metric label="Пульс" value="78 bpm" note="спокойный диапазон" />
          <Metric label="SpO2" value="97%" note="опционально по устройству" />
          <Metric label="Синхронизация" value="12 сек назад" note="source: health bridge" />
          <Metric label="Батарея" value="62%" note="устройство активно" />
        </div>

        <Panel eyebrow="пульс" title="Последние измерения">
          <div className="trend-card">
            {pulseTrend.map((value, index) => (
              <div key={`${value}-${index}`} className="trend-card__point">
                <span style={{ height: `${28 + index * 8}px` }} />
                <small>{value}</small>
              </div>
            ))}
          </div>
        </Panel>

        <Panel
          tone="soft"
          eyebrow="карта"
          title="Последняя геопозиция"
          body="Проспект Мира, 12 · точность 18 м · маршрут спокойный. В MVP этого достаточно, чтобы карта работала как средство реакции, а не как перегруженный трекер."
        >
          <div className="map-preview">
            <div className="map-preview__marker map-preview__marker--start" />
            <div className="map-preview__path" />
            <div className="map-preview__marker map-preview__marker--current" />
          </div>
        </Panel>

        <Panel eyebrow="дальше" title="Отсюда уже растут профиль и медицинская карточка">
          <div className="inline-actions">
            <ActionLink to="/8">Открыть карточку человека</ActionLink>
            <ActionLink to="/9" tone="secondary">
              Открыть финальный summary
            </ActionLink>
          </div>
        </Panel>
      </div>
    </AppShell>
  );
}

export function MedicalCardScreen() {
  return (
    <AppShell
      branch="trust"
      step="Карточка"
      kicker="medical profile"
      title="Карточка человека без перегруженного клинического интерфейса"
      subtitle="Здесь живёт только то, что действительно нужно в тревожной ситуации: контекст, лекарства, заметки и контакты."
      backTo="/7"
    >
      <div className="screen-grid screen-grid--split">
        <Panel eyebrow="основное" title="Медицинский контекст">
          <div className="detail-list">
            <div className="detail-list__row">
              <span>Возраст</span>
              <strong>14 лет</strong>
            </div>
            <div className="detail-list__row">
              <span>Диагноз</span>
              <strong>Наблюдение после синкопальных эпизодов</strong>
            </div>
            <div className="detail-list__row">
              <span>Лекарства</span>
              <strong>Список обновляется врачом</strong>
            </div>
            <div className="detail-list__row">
              <span>Аллергии</span>
              <strong>Не указаны</strong>
            </div>
          </div>
        </Panel>

        <Panel tone="soft" eyebrow="контакты" title="Кого показывать при тревоге">
          <div className="contact-stack">
            <div className="contact-card">
              <strong>Родитель</strong>
              <p>Марина Иванова · приоритет 1</p>
            </div>
            <div className="contact-card">
              <strong>Врач</strong>
              <p>Доктор Смирнов · приоритет 2</p>
            </div>
            <div className="contact-card">
              <strong>Опекун</strong>
              <p>Сергей Петров · резервный контакт</p>
            </div>
          </div>
        </Panel>

        <Panel
          tone="accent"
          eyebrow="заметки"
          title="То, что должно быть видно быстро"
          body="Склонность к панике при резком росте пульса. В поездках не отключать геотрек и не убирать fallback-уведомление врачу."
        />

        <div className="inline-actions">
          <ActionLink to="/9">Перейти к compact summary</ActionLink>
          <ActionLink to="/6" tone="ghost">
            Вернуться в список
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

export function ProfileScreen() {
  return (
    <AppShell
      branch="neutral"
      step="Итог"
      kicker="compact summary"
      title="Спокойный финальный экран состояния"
      subtitle="Если этот React позже пойдёт в мобильную сторону, именно такой компактный summary логичнее всего переносить в native shell."
      backTo="/8"
    >
      <div className="screen-grid">
        <Panel eyebrow="профиль" title="Иванов Иван Иванович" body="Активная связь · устройство на запястье · доверенный доступ выдан">
          <div className="summary-card">
            <div className="summary-card__avatar">ИИ</div>
            <div className="summary-card__body">
              <div className="summary-card__topline">
                <StatusBadge tone="online">онлайн</StatusBadge>
                <span>обновлено 12 сек назад</span>
              </div>
              <div className="summary-card__stats">
                <span>78 bpm</span>
                <span>97% SpO2</span>
                <span>62% battery</span>
              </div>
            </div>
          </div>
        </Panel>

        <Panel tone="soft" eyebrow="доступ" title="Что уже готово как продуктовый каркас">
          <div className="permission-grid">
            <div className="permission-grid__item">
              <strong>Vitals</strong>
              <p>история и текущее состояние</p>
            </div>
            <div className="permission-grid__item">
              <strong>Location</strong>
              <p>последняя точка и тревожный маршрут</p>
            </div>
            <div className="permission-grid__item">
              <strong>Alerts</strong>
              <p>ack на сервере и fanout доверенным лицам</p>
            </div>
            <div className="permission-grid__item">
              <strong>Card</strong>
              <p>медицинские заметки и контакты</p>
            </div>
          </div>
        </Panel>

        <div className="inline-actions">
          <ActionLink to="/">Вернуться на старт</ActionLink>
          <ActionLink to="/6" tone="secondary">
            Открыть список наблюдения
          </ActionLink>
        </div>
      </div>
    </AppShell>
  );
}

