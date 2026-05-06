import { cleanText } from "./json";

export const toIso = (value: unknown, fallback?: string): string => {
  const raw = cleanText(value);
  const parsed = raw ? new Date(raw) : null;
  if (parsed && !Number.isNaN(parsed.getTime())) {
    return parsed.toISOString();
  }
  if (fallback) {
    return fallback;
  }
  return new Date().toISOString();
};

export const toOptionalIso = (value: unknown): string | null => {
  const raw = cleanText(value);
  const parsed = raw ? new Date(raw) : null;
  return parsed && !Number.isNaN(parsed.getTime()) ? parsed.toISOString() : null;
};

export const minIso = (values: string[]): string => {
  return values.slice().sort()[0] ?? new Date().toISOString();
};

export const maxIso = (values: string[]): string => {
  const sorted = values.slice().sort();
  return sorted[sorted.length - 1] ?? new Date().toISOString();
};
