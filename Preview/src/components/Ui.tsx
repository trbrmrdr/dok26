import React, { ButtonHTMLAttributes, InputHTMLAttributes, ReactNode, SelectHTMLAttributes, TextareaHTMLAttributes } from "react";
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

type ButtonProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  tone?: "primary" | "secondary" | "ghost" | "danger";
};

type MetricProps = {
  label: string;
  value: string;
  note?: string;
};

type StatusBadgeProps = {
  tone?: "online" | "warn" | "muted" | "critical";
  children: ReactNode;
};

type FieldProps = {
  label: string;
  hint?: string;
};

type TextFieldProps = FieldProps & InputHTMLAttributes<HTMLInputElement>;
type SelectFieldProps = FieldProps & SelectHTMLAttributes<HTMLSelectElement> & {
  options: Array<{ value: string; label: string }>;
};
type TextAreaFieldProps = FieldProps & TextareaHTMLAttributes<HTMLTextAreaElement>;
type ToggleRowProps = {
  label: string;
  hint?: string;
  checked: boolean;
  onChange: (value: boolean) => void;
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

export function ActionButton({ tone = "primary", type = "button", children, ...props }: ButtonProps) {
  return (
    <button type={type} className={`ui-action ui-action--${tone}`} {...props}>
      {children}
    </button>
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

export function TextField({ label, hint, ...props }: TextFieldProps) {
  return (
    <label className="ui-field">
      <span className="ui-field__label">{label}</span>
      <input className="ui-field__control" {...props} />
      {hint ? <small className="ui-field__hint">{hint}</small> : null}
    </label>
  );
}

export function SelectField({ label, hint, options, ...props }: SelectFieldProps) {
  return (
    <label className="ui-field">
      <span className="ui-field__label">{label}</span>
      <select className="ui-field__control" {...props}>
        {options.map((option) => (
          <option key={option.value} value={option.value}>
            {option.label}
          </option>
        ))}
      </select>
      {hint ? <small className="ui-field__hint">{hint}</small> : null}
    </label>
  );
}

export function TextAreaField({ label, hint, ...props }: TextAreaFieldProps) {
  return (
    <label className="ui-field">
      <span className="ui-field__label">{label}</span>
      <textarea className="ui-field__control ui-field__control--textarea" {...props} />
      {hint ? <small className="ui-field__hint">{hint}</small> : null}
    </label>
  );
}

export function ToggleRow({ label, hint, checked, onChange }: ToggleRowProps) {
  return (
    <div className="ui-toggle">
      <div className="ui-toggle__copy">
        <strong>{label}</strong>
        {hint ? <p>{hint}</p> : null}
      </div>
      <button
        type="button"
        className={`ui-toggle__switch ${checked ? "ui-toggle__switch--on" : ""}`}
        onClick={() => onChange(!checked)}
        aria-pressed={checked}
      >
        <span />
      </button>
    </div>
  );
}
