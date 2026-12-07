// Client side: compact contract rows (contracts-index.json) and the shared filter bar (ContractFilters.astro).
// [date, buyer, supplier, organisation_key, title, amount, direct (1/0/null), SEAO URL]
export type Row = [string, string, string, string, string, number | null, 0 | 1 | null, string];

export interface Filters {
  terms: string[];
  from: string;
  to: string;
  min: number | null;
  max: number | null;
  direct: string;
  buyer: string;
}

export interface Links {
  orgs: Record<string, string>;
  buyers: Record<string, string>;
}

export const links = (window as any).__links as Links;

export const norm = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

export const esc = (s: string) =>
  s.replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]!);

export function loadRows(): Promise<Row[]> {
  return fetch("/contracts-index.json").then((r) => r.json());
}

// "1 000 000", "1M", "250k", "2,5 M" -> number; empty -> null.
export function parseAmount(v: string): number | null {
  const s = v.toLowerCase().replace(/\s|\$/g, "").replace(",", ".");
  if (!s) return null;
  const m = s.match(/^([\d.]+)(k|m|g)?$/);
  if (!m) return null;
  return Number(m[1]) * ({ k: 1e3, m: 1e6, g: 1e9 }[m[2] as "k" | "m" | "g"] ?? 1);
}

export function readFilters(form: HTMLFormElement): Filters {
  const f = new FormData(form);
  return {
    terms: norm(String(f.get("q") ?? "")).split(/\s+/).filter(Boolean),
    from: String(f.get("from")),
    to: String(f.get("to")),
    min: parseAmount(String(f.get("min") ?? "")),
    max: parseAmount(String(f.get("max") ?? "")),
    direct: String(f.get("direct") ?? ""),
    buyer: String(f.get("buyer") ?? ""),
  };
}

export function matches(r: Row, f: Filters): boolean {
  const y = r[0].slice(0, 4);
  if (!r[0] || y < f.from || y > f.to) return false;
  if (f.min != null && (r[5] ?? 0) < f.min) return false;
  if (f.max != null && (r[5] ?? 0) > f.max) return false;
  if (f.direct !== "" && String(r[6]) !== f.direct) return false;
  if (f.buyer && r[1] !== f.buyer) return false;
  if (f.terms.length) {
    const hay = norm(`${r[1]} ${r[2]} ${r[4]}`);
    if (!f.terms.every((t) => hay.includes(t))) return false;
  }
  return true;
}

export function orgLink(key: string, name: string): string {
  const slug = links.orgs[key];
  return slug ? `<a href="/organisation/${slug}">${esc(name)}</a>` : esc(name);
}

export function buyerLink(name: string): string {
  const slug = links.buyers[name];
  return slug ? `<a href="/organisme/${slug}">${esc(name)}</a>` : esc(name);
}

export function downloadCsv(filename: string, head: string[], rows: unknown[][]) {
  const quote = (v: unknown) => {
    const s = v == null ? "" : String(v);
    return /[",\n;]/.test(s) ? `"${s.replace(/"/g, '""')}"` : s;
  };
  const text = [head, ...rows].map((r) => r.map(quote).join(",")).join("\n");
  const a = document.createElement("a");
  a.href = URL.createObjectURL(new Blob(["﻿" + text], { type: "text/csv;charset=utf-8" }));
  a.download = filename;
  a.click();
  URL.revokeObjectURL(a.href);
}

// Pager: "Précédent · 1–50 sur 1 234 · Suivant"
export function renderPager(el: HTMLElement, page: number, size: number, total: number, go: (p: number) => void) {
  const pages = Math.max(1, Math.ceil(total / size));
  const start = total ? page * size + 1 : 0;
  const end = Math.min(total, (page + 1) * size);
  el.innerHTML = `<button type="button" data-p="${page - 1}" ${page <= 0 ? "disabled" : ""}>Précédent</button>
    <span class="small muted">${start.toLocaleString("fr-CA")}–${end.toLocaleString("fr-CA")} sur ${total.toLocaleString("fr-CA")} · page ${page + 1} de ${pages}</span>
    <button type="button" data-p="${page + 1}" ${page >= pages - 1 ? "disabled" : ""}>Suivant</button>`;
  el.querySelectorAll<HTMLButtonElement>("button").forEach((b) => b.addEventListener("click", () => go(Number(b.dataset.p))));
}
