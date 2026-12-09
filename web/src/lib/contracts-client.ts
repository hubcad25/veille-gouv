// Client side: compact contract rows (contracts-index.json) and the shared filter bar (ContractFilters.astro).
// [date, buyer organisation name, supplier, organisation_key, title, amount, direct (1/0/null), SEAO URL,
//  amount to check (1/0), lobbying mandates before (confirmed), lobbying mandates before (probable),
//  buyer_organisation_key, buying unit as published in SEAO, supplier linked by name (1/0)]
export type Row = [string, string, string, string, string, number | null, 0 | 1 | null, string, 0 | 1, number, number, string, string, 0 | 1];

export interface Filters {
  terms: string[];
  from: string;
  to: string;
  min: number | null;
  max: number | null;
  direct: string;
  lobby: string;
  outliers: boolean;
  buyers: Set<string>;
  suppliers: Set<string>;
}

// key -> page href (organisation_key, buyer_organisation_key)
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
    lobby: String(f.get("lobby") ?? ""),
    outliers: f.get("outliers") === "1",
    buyers: new Set(chips.buyer.keys()),
    suppliers: new Set(chips.supplier.keys()),
  };
}

export function matches(r: Row, f: Filters): boolean {
  const y = r[0].slice(0, 4);
  if (!r[0] || y < f.from || y > f.to) return false;
  if (f.min != null && (r[5] ?? 0) < f.min) return false;
  if (f.max != null && (r[5] ?? 0) > f.max) return false;
  if (f.direct !== "" && String(r[6]) !== f.direct) return false;
  if (r[8] && !f.outliers) return false;
  if (f.lobby === "confirmed" && !r[9]) return false;
  if (f.lobby === "any" && !r[9] && !r[10]) return false;
  if (f.lobby === "none" && (r[9] || r[10])) return false;
  if (f.buyers.size && !f.buyers.has(r[11])) return false;
  if (f.suppliers.size && !f.suppliers.has(r[3])) return false;
  if (f.terms.length) {
    const hay = norm(`${r[1]} ${r[12]} ${r[2]} ${r[4]}`);
    if (!f.terms.every((t) => hay.includes(t))) return false;
  }
  return true;
}

export function orgLink(key: string, name: string): string {
  const href = links.orgs[key];
  return href ? `<a href="${esc(href)}">${esc(name)}</a>` : esc(name);
}

export function buyerLink(key: string, name: string): string {
  const href = links.buyers[key];
  return href ? `<a href="${esc(href)}">${esc(name)}</a>` : esc(name);
}

// Supplier award tied to its organisation by name (no NEQ published): discreet marker with a tooltip.
export const NAME_LINK_TIP =
  "Publié au SEAO sans NEQ. Rattaché à ce fournisseur par son nom au Registre des entreprises (nom légal exact, ou départagé par le statut ou le code postal).";

export function nameLinkMark(r: Row): string {
  return r[13] ? `<br><span class="small muted nowrap">rattaché par nom<span class="info" tabindex="0" role="note" aria-label="${esc(NAME_LINK_TIP)}" data-tip="${esc(NAME_LINK_TIP)}">i</span></span>` : "";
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

// Multi-select "chips" (buyers, suppliers): type to search, click a suggestion to add it as a box, × to remove.
// Selection lives in the URL (?organisme=…&fournisseur=…), so other pages can link to a filtered view.
type ChipKind = "buyer" | "supplier";
const PARAM: Record<ChipKind, string> = { buyer: "organisme", supplier: "fournisseur" };

// value -> label
export const chips: Record<ChipKind, Map<string, string>> = { buyer: new Map(), supplier: new Map() };

export function initChips(form: HTMLFormElement, rows: Row[], onChange: () => void) {
  const options: Record<ChipKind, Map<string, { label: string; n: number; key: string }>> = { buyer: new Map(), supplier: new Map() };
  // Buyers: one option per buyer organisation; its units and spellings are searchable too ("arrondissement", "MTQ").
  // Old links (?organisme=<SEAO name>, before step 3.3) are mapped to the organisation through unitToKey.
  const unitToKey = new Map<string, string>();
  for (const r of rows) {
    const b = options.buyer.get(r[11]) ?? { label: r[1], n: 0, key: norm(r[1]) };
    b.n += 1;
    if (!unitToKey.has(r[12])) {
      unitToKey.set(r[12], r[11]);
      if (r[12] !== r[1]) b.key += ` ${norm(r[12])}`;
    }
    unitToKey.set(r[1], r[11]);
    options.buyer.set(r[11], b);
    const s = options.supplier.get(r[3]) ?? { label: r[2], n: 0, key: norm(`${r[2]} ${r[3]}`) };
    s.n += 1;
    options.supplier.set(r[3], s);
  }

  const params = new URLSearchParams(location.search);
  for (const [field, param] of Object.entries(FIELD_PARAMS)) {
    const v = params.get(param);
    const el = form.elements.namedItem(field) as HTMLInputElement | HTMLSelectElement | null;
    if (v == null || !el) continue;
    if (el instanceof HTMLInputElement && el.type === "checkbox") el.checked = v === "1";
    else el.value = v;
  }

  form.querySelectorAll<HTMLElement>("[data-chips]").forEach((box) => {
    const kind = box.dataset.chips as ChipKind;
    const list = box.querySelector(".chip-list") as HTMLElement;
    const input = box.querySelector("input") as HTMLInputElement;
    const suggest = box.querySelector(".suggest") as HTMLUListElement;
    let active = 0;
    let shown: string[] = [];

    for (const p of params.getAll(PARAM[kind])) {
      const v = kind === "buyer" && !options.buyer.has(p) ? unitToKey.get(p) ?? p : p;
      const o = options[kind].get(v);
      if (o) chips[kind].set(v, o.label);
    }

    const changed = () => {
      const url = new URL(location.href);
      url.searchParams.delete(PARAM[kind]);
      for (const v of chips[kind].keys()) url.searchParams.append(PARAM[kind], v);
      history.replaceState(null, "", url);
      drawChips();
      onChange();
    };

    function drawChips() {
      list.innerHTML = [...chips[kind]]
        .map(([v, label]) => `<span class="chip">${esc(label)}<button type="button" aria-label="Retirer ${esc(label)}" data-v="${esc(v)}">×</button></span>`)
        .join("");
      list.querySelectorAll<HTMLButtonElement>("button").forEach((b) =>
        b.addEventListener("click", () => {
          chips[kind].delete(b.dataset.v!);
          changed();
        }),
      );
    }

    function drawSuggest() {
      const terms = norm(input.value).split(/\s+/).filter(Boolean);
      if (!terms.length) {
        suggest.hidden = true;
        return;
      }
      shown = [...options[kind]]
        .filter(([v, o]) => !chips[kind].has(v) && terms.every((t) => o.key.includes(t)))
        .sort((a, b) => b[1].n - a[1].n)
        .slice(0, 8)
        .map(([v]) => v);
      active = 0;
      suggest.innerHTML = shown.length
        ? shown
            .map((v, i) => {
              const o = options[kind].get(v)!;
              return `<li role="option" data-i="${i}" class="${i === active ? "active" : ""}">${esc(o.label)} <span class="muted">${o.n} contrat${o.n > 1 ? "s" : ""}</span></li>`;
            })
            .join("")
        : `<li class="muted">Aucun résultat</li>`;
      suggest.hidden = false;
      suggest.querySelectorAll<HTMLLIElement>("li[data-i]").forEach((li) =>
        li.addEventListener("mousedown", (e) => {
          e.preventDefault();
          pick(Number(li.dataset.i));
        }),
      );
    }

    function pick(i: number) {
      const v = shown[i];
      if (v === undefined) return;
      chips[kind].set(v, options[kind].get(v)!.label);
      input.value = "";
      suggest.hidden = true;
      changed();
    }

    input.addEventListener("input", drawSuggest);
    input.addEventListener("blur", () => (suggest.hidden = true));
    input.addEventListener("keydown", (e) => {
      if (e.key === "Enter") {
        e.preventDefault();
        pick(active);
      } else if (e.key === "ArrowDown" || e.key === "ArrowUp") {
        e.preventDefault();
        active = Math.max(0, Math.min(shown.length - 1, active + (e.key === "ArrowDown" ? 1 : -1)));
        suggest.querySelectorAll("li[data-i]").forEach((li, i) => li.classList.toggle("active", i === active));
      } else if (e.key === "Backspace" && !input.value && chips[kind].size) {
        chips[kind].delete([...chips[kind].keys()].pop()!);
        changed();
      } else if (e.key === "Escape") {
        suggest.hidden = true;
      }
    });
    box.addEventListener("click", (e) => {
      if (e.target === box || e.target === list) input.focus();
    });
    drawChips();
  });
}

// Form field -> URL parameter, so a shared link reopens the same filters (chips have their own, see PARAM).
const FIELD_PARAMS: Record<string, string> = {
  q: "q", from: "de", to: "a", min: "min", max: "max", direct: "gre_a_gre", lobby: "lobbying", outliers: "a_verifier",
};

function syncUrl(form: HTMLFormElement) {
  const url = new URL(location.href);
  for (const [field, param] of Object.entries(FIELD_PARAMS)) {
    const el = form.elements.namedItem(field) as HTMLInputElement | HTMLSelectElement | null;
    if (!el) continue;
    const v = el instanceof HTMLInputElement && el.type === "checkbox" ? (el.checked ? "1" : "") : el.value;
    const isDefault = !v || (field === "from" && v === (el as HTMLSelectElement).options[0]?.value) ||
      (field === "to" && v === (el as HTMLSelectElement).options[(el as HTMLSelectElement).options.length - 1]?.value);
    if (isDefault) url.searchParams.delete(param);
    else url.searchParams.set(param, v);
  }
  history.replaceState(null, "", url);
}

// Filter-bar events, except typing inside a chip box (handled by initChips).
export function onFilterInput(form: HTMLFormElement, apply: () => void) {
  form.addEventListener("input", (e) => {
    if ((e.target as HTMLElement).closest("[data-chips]")) return;
    syncUrl(form);
    apply();
  });
}
