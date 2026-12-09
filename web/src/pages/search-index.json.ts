// Small index for the client-side search: organisations (name, other names, NEQ) and buyer organisations
// (name, SEAO units and spellings, NEQ). An organisation that buys and supplies is in both groups, same page.
import { organisations, organisationHref, buyers, buyerHref } from "../lib/data";

export function GET() {
  const orgs = organisations.map((o) => ({
    kind: "org",
    href: organisationHref(o.organisation_key),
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
    href: buyerHref(b.organisation_key),
    name: b.name,
    other: [...new Set([b.req_legal_name, ...b.units.map((u) => u.name)])].filter((n): n is string => !!n && n !== b.name),
    meta: [b.is_municipal ? "Organisme municipal" : "Organisme public", b.neq && `NEQ ${b.neq}`].filter(Boolean).join(" · "),
    hasNeq: !!b.neq,
    keys: b.neq ?? "",
    n: b.contract_count,
    total: b.total_amount,
  }));
  return new Response(JSON.stringify([...publicBuyers, ...orgs]), { headers: { "Content-Type": "application/json" } });
}
