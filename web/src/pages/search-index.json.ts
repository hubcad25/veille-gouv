// Small index for the client-side search: organisations (name, other names, NEQ) and public buyers.
import { organisations, organisationSlug, buyers, buyerSlug } from "../lib/data";

export function GET() {
  const orgs = organisations.map((o) => ({
    kind: "org",
    href: `/organisation/${organisationSlug(o.organisation_key)}`,
    name: o.name,
    other: [...new Set([o.seao_name, o.req_legal_name, ...o.other_names.map((n) => n.name)])].filter(
      (n): n is string => !!n && n !== o.name,
    ),
    // NEQ, status and city first: they are what tells homonyms apart (3 Deloitte, 3 Microsoft Canada)
    meta: o.neq ? [`NEQ ${o.neq}`, o.req_status, o.seao_locality].filter(Boolean).join(" · ") : o.seao_locality ?? "",
    hasNeq: !!o.neq,
    keys: o.neq ?? "",
    n: o.contract_count,
    total: o.total_amount,
  }));
  const publicBuyers = buyers.map((b) => ({
    kind: "buyer",
    href: `/organisme/${buyerSlug(b.buyer_name)}`,
    name: b.buyer_name,
    other: [],
    meta: b.is_municipal ? "Organisme municipal" : "Organisme public",
    hasNeq: false,
    keys: "",
    n: b.contract_count,
    total: b.total_amount,
  }));
  return new Response(JSON.stringify([...publicBuyers, ...orgs]), { headers: { "Content-Type": "application/json" } });
}
