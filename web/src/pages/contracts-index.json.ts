// Every contract in the sample (organisation and buyer pages), compact rows for the /contrats list.
// Columns: date (ISO, Quebec time), buyer, supplier, supplier NEQ, title, amount, direct award (1/0/null), SEAO URL.
import { organisations, buyers, contractsOf, contractsOfBuyer } from "../lib/data";
import { isoDate } from "../lib/format";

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
    ]);
  };
  organisations.forEach((o) => contractsOf(o.organisation_key).forEach((c) => add({ ...c, supplier_neq: null })));
  buyers.forEach((b) => contractsOfBuyer(b.buyer_name).forEach(add));
  const rows = [...seen.values()].sort((a, b) => String(b[0]).localeCompare(String(a[0])));
  return new Response(JSON.stringify(rows), { headers: { "Content-Type": "application/json" } });
}
