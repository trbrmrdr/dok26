import React, { ReactNode } from "react";
import { Link } from "react-router-dom";

type AppShellProps = {
  branch?: "neutral" | "control" | "trust" | "signal";
  step: string;
  kicker: string;
  title: string;
  subtitle: string;
  backTo?: string;
  children: ReactNode;
};

export default function AppShell({
  branch = "neutral",
  step,
  kicker,
  title,
  subtitle,
  backTo,
  children,
}: AppShellProps) {
  return (
    <main className={`app-shell app-shell--${branch}`}>
      <div className="app-shell__ambient app-shell__ambient--one" />
      <div className="app-shell__ambient app-shell__ambient--two" />
      <div className="app-shell__frame">
        <header className="app-shell__header">
          <div className="app-shell__header-row">
            {backTo ? (
              <Link to={backTo} className="app-shell__back">
                Назад
              </Link>
            ) : (
              <span className="app-shell__back app-shell__back--muted">dok26</span>
            )}
            <span className="app-shell__step">{step}</span>
          </div>
          <div className="app-shell__headline">
            <span className="app-shell__kicker">{kicker}</span>
            <h1>{title}</h1>
            <p>{subtitle}</p>
          </div>
        </header>
        <section className="app-shell__content">{children}</section>
      </div>
    </main>
  );
}

