// Links shared by pages (build time) and client scripts.

// /contrats pre-filtered on a supplier (organisation_key) and/or a buyer (name).
export function contractsUrl(opts: { supplier?: string; buyer?: string }): string {
  const p = new URLSearchParams();
  if (opts.buyer) p.append("organisme", opts.buyer);
  if (opts.supplier) p.append("fournisseur", opts.supplier);
  return `/contrats?${p}`;
}

// /classements on a given tab ("supplier" is the default and stays out of the URL), pre-filtered like contractsUrl.
export type RankingView = "supplier" | "buyer";
export const VIEW_PARAM: Record<RankingView, string> = { supplier: "fournisseurs", buyer: "organismes" };

export function rankingsUrl(opts: { view: RankingView; supplier?: string; buyer?: string }): string {
  const p = new URLSearchParams();
  if (opts.view !== "supplier") p.append("vue", VIEW_PARAM[opts.view]);
  if (opts.buyer) p.append("organisme", opts.buyer);
  if (opts.supplier) p.append("fournisseur", opts.supplier);
  const qs = p.toString();
  return qs ? `/classements?${qs}` : "/classements";
}
