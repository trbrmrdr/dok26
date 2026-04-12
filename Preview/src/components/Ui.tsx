import React, { ReactNode } from "react";
import { Link } from "react-router-dom";

type PanelProps = {
  eyebrow?: string;
  title?: string;
  body?: string;
  children?: ReactNode;
  tone?: "default" | "soft" | "accent" | "danger";
};

type ActionLinkProps = {
  to: string;
  children: ReactNode;
  tone?: "primary" | "secondary" | "ghost";
};

type MetricProps = {
  label: string;
  value: string;
  note?: string;
};

type StatusBadgeProps = {
  tone?: "online" | "warn" | "muted";
  children: ReactNode;
};

export function Panel({
  eyebrow,
  title,
  body,
  children,
  tone = "default",
}: PanelProps) {
  return (
    <article className={`ui-panel ui-panel--${tone}`}>
      {(eyebrow || title || body) && (
        <div className="ui-panel__copy">
          {eyebrow ? <span className="ui-panel__eyebrow">{eyebrow}</span> : null}
          {title ? <h2>{title}</h2> : null}
          {body ? <p>{body}</p> : null}
        </div>
      )}
      {children}
    </article>
  );
}

export function ActionLink({ to, children, tone = "primary" }: ActionLinkProps) {
  return (
    <Link to={to} className={`ui-action ui-action--${tone}`}>
      {children}
    </Link>
  );
}

export function Metric({ label, value, note }: MetricProps) {
  return (
    <div className="ui-metric">
      <span className="ui-metric__label">{label}</span>
      <strong>{value}</strong>
      {note ? <small>{note}</small> : null}
    </div>
  );
}

export function StatusBadge({ tone = "muted", children }: StatusBadgeProps) {
  return <span className={`ui-badge ui-badge--${tone}`}>{children}</span>;
}

