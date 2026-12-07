// Data access for the pages. Today: JSON sample from the marts (scripts/web_sample.py).
// Later: the same shapes read from Cloudflare D1, so the pages do not change.
import organisationsJson from "../data/organisations.json";
import contractsJson from "../data/contracts.json";
import mandatesJson from "../data/mandates.json";
import buyersJson from "../data/buyers.json";
import buyerContractsJson from "../data/buyer_contracts.json";

export interface Buyer {
  buyer_name: string;
  contract_count: number;
  total_amount: number | null;
}

export interface OtherName {
  name: string;
  name_type: string | null;
  is_current: boolean;
  start_date: string | null;
  end_date: string | null;
}

export interface Organisation {
  organisation_key: string;
  neq: string | null;
  name: string;
  name_source: "REQ" | "SEAO";
  is_in_req: boolean;
  seao_name: string | null;
  seao_locality: string | null;
  seao_region: string | null;
  req_legal_name: string | null;
  req_status: string | null;
  req_is_active: boolean | null;
  req_registration_date: string | null;
  req_incorporation_date: string | null;
  req_legal_form: string | null;
  req_employees_range: string | null;
  req_activity: string | null;
  req_address_line1: string | null;
  req_address_line2: string | null;
  req_address_line3: string | null;
  req_snapshot_date: string | null;
  contract_count: number;
  total_amount: number | null;
  direct_award_amount: number | null;
  direct_award_count: number;
  known_method_count: number;
  outlier_count: number;
  outlier_amount: number | null;
  first_award_utc: string | null;
  last_award_utc: string | null;
  seao_last_seen_week_start: string | null;
  top_buyers: Buyer[];
  other_names: OtherName[];
}

export interface Contract {
  contract_key: string;
  ocid: string;
  organisation_key: string;
  supplier_name: string;
  buyer_name: string;
  buyer_is_municipal: boolean | null;
  tender_title: string | null;
  main_procurement_category: string | null;
  procurement_method_details: string | null;
  is_direct_award: boolean | null;
  number_of_tenderers: number | null;
  award_amount: number | null;
  contract_amount: number | null;
  amount: number | null;
  amendment_count: number | null;
  is_amount_outlier: boolean;
  award_date_utc: string | null;
  contract_end_date_utc: string | null;
  seao_url: string | null;
}

export interface Mandate {
  mandate_id: string;
  organisation_key: string;
  client_name: string;
  client_neq: string | null;
  link_method: "neq" | "name";
  link_confidence: number;
  lobbyist_name: string;
  firm_name: string | null;
  mandate_type: string;
  institutions: string[];
  subject: string;
  from_date: string;
  to_date: string;
  source_url: string;
  is_simulated: boolean;
}

export interface BuyerYear {
  year: number;
  contract_count: number;
  total_amount: number | null;
  direct_award_count: number;
  direct_award_amount: number | null;
}

export interface BuyerSupplier {
  organisation_key: string;
  neq: string | null;
  name: string;
  contract_count: number;
  total_amount: number | null;
  direct_award_count: number;
}

export interface PublicBuyer {
  buyer_name: string;
  is_municipal: boolean | null;
  contract_count: number;
  total_amount: number | null;
  direct_award_count: number;
  known_method_count: number;
  direct_award_amount: number | null;
  supplier_count: number;
  outlier_count: number;
  outlier_amount: number | null;
  first_award_utc: string | null;
  last_award_utc: string | null;
  years: BuyerYear[];
  top_suppliers: BuyerSupplier[];
}

export type BuyerContract = Pick<
  Contract,
  | "contract_key" | "ocid" | "organisation_key" | "supplier_name" | "buyer_name" | "tender_title"
  | "main_procurement_category" | "is_direct_award" | "amount" | "amendment_count" | "is_amount_outlier"
  | "award_date_utc" | "seao_url"
> & { supplier_neq: string | null };

export const organisations = organisationsJson as Organisation[];
export const buyers = buyersJson as PublicBuyer[];
const buyerContracts = buyerContractsJson as Record<string, BuyerContract[]>;
const contractsByOrg = contractsJson as Record<string, Contract[]>;
const mandates = mandatesJson as Mandate[];

export function contractsOf(key: string): Contract[] {
  return contractsByOrg[key] ?? [];
}

export function mandatesOf(key: string): Mandate[] {
  return mandates
    .filter((m) => m.organisation_key === key)
    .sort((a, b) => b.from_date.localeCompare(a.from_date));
}

// Mandates aimed at the contract's buyer that started before the award (within 2 years).
export function lobbyingBefore(contract: Contract, orgMandates: Mandate[]): Mandate[] {
  if (!contract.award_date_utc) return [];
  const award = contract.award_date_utc.slice(0, 10);
  const twoYearsBefore = `${Number(award.slice(0, 4)) - 2}${award.slice(4)}`;
  return orgMandates.filter(
    (m) =>
      m.institutions.includes(contract.buyer_name) &&
      m.from_date <= award &&
      m.from_date >= twoYearsBefore,
  );
}

// Freshness shown next to every figure.
export const freshness = {
  seao: organisations.reduce<string | null>(
    (max, o) => (o.seao_last_seen_week_start && (!max || o.seao_last_seen_week_start > max) ? o.seao_last_seen_week_start : max),
    null,
  ),
  req: organisations.find((o) => o.req_snapshot_date)?.req_snapshot_date ?? null,
};

// Buyers have no stable id in SEAO: the URL slug is derived from the name. Names that differ only by case or
// accents (same buyer typed twice, e.g. "Ministère des Transports et de la Mobilité durable" / "mobilité")
// get a numbered slug until buyers are resolved in dbt.
function slugify(name: string): string {
  return name
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 80);
}

// key -> unique slug; a key whose slug is taken gets "-2", "-3"...
function uniqueSlugs(keys: string[], toSlug: (key: string) => string): Map<string, string> {
  const out = new Map<string, string>();
  const used = new Set<string>();
  for (const key of keys) {
    const base = toSlug(key);
    let slug = base;
    for (let i = 2; used.has(slug); i++) slug = `${base}-${i}`;
    used.add(slug);
    out.set(key, slug);
  }
  return out;
}

const slugByBuyer = uniqueSlugs(buyers.map((b) => b.buyer_name), slugify);

export function buyerSlug(name: string): string {
  return slugByBuyer.get(name) ?? slugify(name);
}

// Organisation URL: the NEQ, else "nom-" + the name (NAME: keys, no NEQ until step 3 resolves them).
// Names that differ only by punctuation ("Microsoft Corporation" / "Microsoft Corporation,") get a numbered slug.
// Largest organisations first, so they keep the plain slug.
const orgSlugs = uniqueSlugs(
  [...organisations].sort((a, b) => b.contract_count - a.contract_count).map((o) => o.organisation_key),
  (key) => (/^\d{10}$/.test(key) ? key : `nom-${slugify(key.replace(/^NAME:/, ""))}`),
);

export function organisationSlug(key: string): string {
  return orgSlugs.get(key)!;
}

// Link targets, only for pages that exist in the sample.
export function buyerHref(name: string): string | null {
  return slugByBuyer.has(name) ? `/organisme/${slugByBuyer.get(name)}` : null;
}

// Plain key -> slug maps, for client-side scripts.
export const organisationSlugs = Object.fromEntries(orgSlugs);
export const buyerSlugs = Object.fromEntries(slugByBuyer);

export function organisationHref(key: string | null | undefined): string | null {
  return key && orgSlugs.has(key) ? `/organisation/${orgSlugs.get(key)}` : null;
}

export function contractsOfBuyer(name: string): BuyerContract[] {
  return buyerContracts[name] ?? [];
}

// Lobbying mandates that name this buyer among the targeted institutions.
export function mandatesTargeting(name: string): Mandate[] {
  return mandates.filter((m) => m.institutions.includes(name)).sort((a, b) => b.from_date.localeCompare(a.from_date));
}
