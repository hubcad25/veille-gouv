// Links shared by pages (build time) and client scripts.

// /contrats pre-filtered on a supplier (organisation_key) and/or a buyer (name).
export function contractsUrl(opts: { supplier?: string; buyer?: string }): string {
  const p = new URLSearchParams();
  if (opts.buyer) p.append("organisme", opts.buyer);
  if (opts.supplier) p.append("fournisseur", opts.supplier);
  return `/contrats?${p}`;
}
