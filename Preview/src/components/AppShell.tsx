import React, { ReactNode } from "react";
import { Link, useLocation } from "react-router-dom";
import { useAppState } from "../state/AppState";

type AppShellProps = {
  branch?: "neutral" | "control" | "trust" | "signal";
  step: string;
  kicker: string;
  title: string;
  subtitle: string;
  backTo?: string;
  children: ReactNode;
};

const navItems = [
  { to: "/", label: "Старт" },
  { to: "/6", label: "Люди" },
  { to: "/5", label: "SOS" },
  { to: "/9", label: "Профиль" },
];

export default function AppShell({
  branch = "neutral",
  step,
  kicker,
  title,
  subtitle,
  backTo,
  children,
}: AppShellProps) {
  const location = useLocation();
  const { flash, serverSyncStatus } = useAppState();

  return (
    <main className={`app-shell app-shell--${branch}`}>
      <div className="app-shell__halo app-shell__halo--top" />
      <div className="app-shell__halo app-shell__halo--bottom" />
      <div className="app-device">
        <div className="app-device__status">
          <span>9:41</span>
          <div className="app-device__status-icons">
            <span />
            <span />
            <span />
          </div>
        </div>

        <div className="app-device__screen">
          <header className="app-header">
            <div className="app-header__topline">
              {backTo ? (
                <Link to={backTo} className="app-header__back">
                  Назад
                </Link>
              ) : (
                <span className="app-header__brand">watch guard</span>
              )}
              <span className="app-header__step">{step}</span>
            </div>

            <div className="app-header__copy">
              <span className="app-header__kicker">{kicker}</span>
              <h1>{title}</h1>
              <p>{subtitle}</p>
            </div>
          </header>

          {flash ? (
            <div className={`app-flash app-flash--${flash.tone}`}>
              <strong>{flash.tone === "danger" ? "Тревога" : "Статус"}</strong>
              <span>{flash.text}</span>
            </div>
          ) : null}

          <section className="app-content">{children}</section>

          <nav className="app-nav">
            {navItems.map((item) => {
              const active = location.pathname === item.to;
              return (
                <Link key={item.to} to={item.to} className={`app-nav__item ${active ? "app-nav__item--active" : ""}`}>
                  {item.label}
                </Link>
              );
            })}
          </nav>
        </div>
        {!serverSyncStatus.available ? (
          <div className="app-server-badge">{serverSyncStatus.label}</div>
        ) : null}
      </div>
    </main>
  );
}
