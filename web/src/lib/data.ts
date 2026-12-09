// Data access for the pages. Today: JSON sample from the marts (scripts/web_sample.py).
// Later: the same shapes read from Cloudflare D1, so the pages do not change.
import organisationsJson from "../data/organisations.json";
import contractsJson from "../data/contracts.json";
import mandatesJson from "../data/mandates.json";
import buyersJson from "../data/buyers.json";
import buyerContractsJson from "../data/buyer_contracts.json";

// Top buyer of a supplier: a buyer organisation (fct_contrat.buyer_organisation_key).
export interface Buyer {
  buyer_organisation_key: string;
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
  seao_key_count: number;
  is_seao_buyer: boolean;
  seao_buyer_name: string | null;
  seao_buyer_award_count: number | null;
  seao_buyer_amount: number | null;
  contract_count: number;
  name_linked_count: number;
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

// How a supplier award was tied to its organisation (fct_contrat.match_method, step 3).
export type MatchMethod =
  | "neq" | "name_exact" | "name_tiebreak_status" | "name_tiebreak_postal" | "other_name_postal"
  | "name_current_legal" | "unmatched";

export interface Contract {
  contract_key: string;
  ocid: string;
  organisation_key: string;
  match_method: MatchMethod;
  supplier_name: string;
  buyer_organisation_key: string;
  buyer_org_name: string;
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
  institution_keys: string[];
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

// Buying unit or spelling as published in SEAO (fct_contrat.buyer_name), grouped under its organisation.
export interface BuyerUnit {
  name: string;
  contract_count: number;
  total_amount: number | null;
}

// Identity fields shared by organisations and buyers (Registre des entreprises).
export type Identity = Pick<
  Organisation,
  | "neq" | "is_in_req" | "req_legal_name" | "req_status" | "req_is_active" | "req_registration_date"
  | "req_incorporation_date" | "req_legal_form" | "req_employees_range" | "req_activity" | "req_address_line1"
  | "req_address_line2" | "req_address_line3" | "req_snapshot_date" | "other_names"
>;

// Public buyer = buyer organisation (dim_organisation, is_seao_buyer), same key space as suppliers.
export interface PublicBuyer extends Identity {
  organisation_key: string;
  name: string;
  is_seao_supplier: boolean;
  seao_buyer_name_count: number;
  seao_buyer_id_count: number;
  units: BuyerUnit[];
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
  | "contract_key" | "ocid" | "organisation_key" | "match_method" | "supplier_name" | "buyer_organisation_key"
  | "buyer_org_name" | "buyer_name" | "tender_title"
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
      m.institution_keys.includes(contract.buyer_organisation_key) &&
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
function uniqueSlugs(keys: string[], toSlug: (key: string) => string, used = new Set<string>()): Map<string, string> {
  const out = new Map<string, string>();
  for (const key of keys) {
    const base = toSlug(key);
    let slug = base;
    for (let i = 2; used.has(slug); i++) slug = `${base}-${i}`;
    used.add(slug);
    out.set(key, slug);
  }
  return out;
}

// Buyer URL: /organisme/<slug of the organisation name>, largest buyers first (buyers.json is sorted by amount).
const buyerByKey = new Map(buyers.map((b) => [b.organisation_key, b]));
const usedBuyerSlugs = new Set<string>();
const slugByBuyer = uniqueSlugs(buyers.map((b) => b.organisation_key), (key) => slugify(buyerByKey.get(key)!.name), usedBuyerSlugs);

// Old buyer URLs (before step 3.3, one page per SEAO spelling): each unit or spelling gets its slug, numbered the
// same way (the second "Mobilité durable" spelling was "-2"), and redirects to its organisation.
export const buyerAliasSlugs: { slug: string; key: string }[] = [
  ...uniqueSlugs(
    buyers.flatMap((b) => b.units.map((u) => `${b.organisation_key}\u0000${u.name}`)),
    (k) => slugify(k.split("\u0000")[1]),
    new Set(),
  ),
]
  .filter(([, slug]) => !usedBuyerSlugs.has(slug))
  .filter(([, slug], i, all) => all.findIndex(([, s]) => s === slug) === i)
  .map(([k, slug]) => ({ slug, key: k.split("\u0000")[0] }));

export function buyerOf(key: string): PublicBuyer | undefined {
  return buyerByKey.get(key);
}

export function buyerSlug(key: string): string {
  return slugByBuyer.get(key)!;
}

export function buyerHref(key: string | null | undefined): string | null {
  return key && slugByBuyer.has(key) ? `/organisme/${slugByBuyer.get(key)}` : null;
}

// Organisation URL: the NEQ, else "nom-" + the normalized name (NAME: key).
// Largest organisations first, so they keep the plain slug.
const orgSlugs = uniqueSlugs(
  [...organisations].sort((a, b) => b.contract_count - a.contract_count).map((o) => o.organisation_key),
  (key) => (/^\d{10}$/.test(key) ? key : `nom-${slugify(key.replace(/^NAME:/, ""))}`),
);

export function organisationSlug(key: string): string {
  return orgSlugs.get(key)!;
}

// An organisation that buys and supplies (Hydro-Québec) has one page, the buyer page, with a supplier section:
// its /organisation/<NEQ> URL redirects there.
export function isAlsoBuyerPage(key: string): boolean {
  return orgSlugs.has(key) && slugByBuyer.has(key);
}

// Link to an organisation as supplier; section "lobbying" for its mandates.
export function organisationHref(key: string | null | undefined, section?: "lobbying"): string | null {
  if (!key || !orgSlugs.has(key)) return null;
  if (slugByBuyer.has(key)) return `${buyerHref(key)}#${section ? "fournisseur-lobbying" : "fournisseur"}`;
  return `/organisation/${orgSlugs.get(key)}${section ? "#lobbying" : ""}`;
}

// key -> href maps, for client-side scripts.
export const organisationLinks = Object.fromEntries([...orgSlugs.keys()].map((k) => [k, organisationHref(k)!]));
export const buyerLinks = Object.fromEntries([...slugByBuyer.keys()].map((k) => [k, buyerHref(k)!]));

export function contractsOfBuyer(key: string): BuyerContract[] {
  return buyerContracts[key] ?? [];
}

// Lobbying mandates that name this buyer organisation among the targeted institutions.
export function mandatesTargeting(key: string): Mandate[] {
  return mandates.filter((m) => m.institution_keys.includes(key)).sort((a, b) => b.from_date.localeCompare(a.from_date));
}

const organisationByKey = new Map(organisations.map((o) => [o.organisation_key, o]));

export function organisationOf(key: string): Organisation | undefined {
  return organisationByKey.get(key);
}
