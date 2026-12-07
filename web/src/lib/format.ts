// Display formatting (fr-CA). Stored times are UTC; converted to Quebec time here only.
const TZ = "America/Toronto";

const money = new Intl.NumberFormat("fr-CA", { style: "currency", currency: "CAD", maximumFractionDigits: 0 });
const integer = new Intl.NumberFormat("fr-CA");
const shortDate = new Intl.DateTimeFormat("fr-CA", { year: "numeric", month: "short", day: "numeric", timeZone: TZ });
const longDate = new Intl.DateTimeFormat("fr-CA", { year: "numeric", month: "long", day: "numeric", timeZone: TZ });

export function formatMoney(v: number | null | undefined): string {
  return v == null ? "—" : money.format(v);
}

// 108 643 994 $ -> "108,6 M$" for the big figures.
export function formatMoneyShort(v: number | null | undefined): string {
  if (v == null) return "—";
  const abs = Math.abs(v);
  const fmt = (n: number, unit: string) =>
    `${n.toLocaleString("fr-CA", { maximumFractionDigits: n < 10 ? 1 : 0 })} ${unit}`;
  if (abs >= 1e9) return fmt(v / 1e9, "G$");
  if (abs >= 1e6) return fmt(v / 1e6, "M$");
  if (abs >= 1e3) return fmt(v / 1e3, "k$");
  return money.format(v);
}

export function formatInt(v: number | null | undefined): string {
  return v == null ? "—" : integer.format(v);
}

export function formatPct(v: number | null): string {
  return v == null ? "—" : `${Math.round(v * 100)} %`;
}

// Timestamps (…T04:00:00, UTC) are converted; plain dates (YYYY-MM-DD) are shown as is.
function toDate(v: string): Date {
  return v.length === 10 ? new Date(`${v}T12:00:00Z`) : new Date(`${v}Z`);
}

export function formatDate(v: string | null | undefined): string {
  return v ? shortDate.format(toDate(v)) : "—";
}

export function formatDateLong(v: string | null | undefined): string {
  return v ? longDate.format(toDate(v)) : "—";
}

// ISO date in Quebec time, for sorting and CSV.
export function isoDate(v: string | null | undefined): string {
  if (!v) return "";
  if (v.length === 10) return v;
  return toDate(v).toLocaleDateString("en-CA", { timeZone: TZ });
}
