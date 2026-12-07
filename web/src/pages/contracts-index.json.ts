// Every contract in the sample (organisation and buyer pages), compact rows for the /contrats list.
// Columns: date (ISO, Quebec time), buyer, supplier, organisation_key, title, amount, direct award (1/0/null), SEAO URL,
// amount to check (1/0), lobbying mandates before (confirmed), lobbying mandates before (probable).
import { organisations, buyers, contractsOf, contractsOfBuyer, mandatesOf, lobbyingBefore, type Contract } from "../lib/data";
import { isoDate } from "../lib/format";

function lobbyCounts(c: Pick<Contract, "award_date_utc" | "buyer_name" | "organisation_key">): [number, number] {
  const before = lobbyingBefore(c as Contract, mandatesOf(c.organisation_key));
  const confirmed = before.filter((m) => m.link_method === "neq").length;
  return [confirmed, before.length - confirmed];
}

export function GET() {
  const seen = new Map<string, unknown[]>();
  const add = (c: ReturnType<typeof contractsOfBuyer>[number]) => {
    if (seen.has(c.contract_key)) return;
    seen.set(c.contract_key, [
      isoDate(c.award_date_utc),
      c.buyer_name,
      c.supplier_name,
      c.organisation_key,
      c.tender_title ?? "",
      c.amount,
      c.is_direct_award == null ? null : c.is_direct_award ? 1 : 0,
      c.seao_url ?? "",
      c.is_amount_outlier ? 1 : 0,
      ...lobbyCounts(c),
    ]);
  };
  organisations.forEach((o) => contractsOf(o.organisation_key).forEach((c) => add({ ...c, supplier_neq: null })));
  buyers.forEach((b) => contractsOfBuyer(b.buyer_name).forEach(add));
  const rows = [...seen.values()].sort((a, b) => String(b[0]).localeCompare(String(a[0])));
  return new Response(JSON.stringify(rows), { headers: { "Content-Type": "application/json" } });
}
