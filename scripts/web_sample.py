# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python[pandas]>=3.12"]
# ///
"""Sample of the marts for the web UI shell (web/), plus simulated lobbying mandates.

Usage : uv run scripts/web_sample.py
Writes web/src/data/{organisations,contracts,buyers,buyer_contracts,mandates}.json (gitignored).
Temporary: replaced by the nightly MARTS -> D1 export (docs/vision_ia.md). Reads MARTS with the dbt
service user (the loader role has no rights on MARTS).
Lobbying is fully fictional (no Carrefour Lobby data): fake lobbyists and firms, institutions taken from
each organisation's real buyers, dates a few months before a real award, so the "lobbying before this
contract" display can be exercised. Every mandate has is_simulated = true.
Totals exclude amounts flagged is_amount_outlier (e.g. a 6 000 036 046 $ toilet paper contract): counted apart
in outlier_count / outlier_amount and shown "à vérifier" on the site.
"""

import json
import os
import random
import zlib
from datetime import date, timedelta
from decimal import Decimal
from pathlib import Path

import snowflake.connector

OUT = Path(__file__).resolve().parent.parent / "web" / "src" / "data"
CONTRACTS_PER_ORG = 150
BUYERS = 120
CONTRACTS_PER_BUYER = 150
SEED = 20261207

SELECTION = """
with stats as (
    select organisation_key, count(*) as n, sum(iff(is_amount_outlier, 0, amount)) as total
    from MARTS.FCT_CONTRAT
    group by 1
),
candidates as (
    select o.organisation_key, s.n, s.total, o.name, o.req_legal_name, o.neq is not null as has_neq
    from MARTS.DIM_ORGANISATION o
    join stats s using (organisation_key)
),
picked as (
    (select organisation_key from candidates where has_neq order by total desc limit 150)
    union
    (select organisation_key from candidates where name ilike any ('%microsoft%', '%cgi %', '%cgi inc%',
        '%ibm%', '%deloitte%', '%hydro%', '%pomerleau%', '%wsp%', '%sncl%', '%atkins%', '%kpmg%')
     order by total desc limit 40)
    union
    (select organisation_key from candidates where regexp_like(name, '^[0-9]{4}-[0-9]{4} Qu.bec.*', 'i')
     order by n desc limit 60)
    union
    (select organisation_key from candidates where has_neq and n >= 5 order by hash(organisation_key) limit 100)
    union
    -- no NEQ (individuals, foreign suppliers, missing NEQ): keyed by name until step 3
    (select organisation_key from candidates where not has_neq order by total desc limit 60)
)
select organisation_key from picked
"""

ORGANISATIONS = """
select o.organisation_key, o.neq, o.name, o.name_source, o.is_in_req, o.seao_name, o.seao_locality,
    o.seao_region, o.req_legal_name, o.req_status, o.req_is_active, o.req_registration_date,
    o.req_incorporation_date, o.req_legal_form, o.req_employees_range, o.req_activity,
    o.req_address_line1, o.req_address_line2, o.req_address_line3, o.req_snapshot_date,
    count(*) as contract_count,
    sum(iff(c.is_amount_outlier, 0, c.amount)) as total_amount,
    sum(iff(c.is_direct_award and not c.is_amount_outlier, c.amount, 0)) as direct_award_amount,
    count_if(c.is_direct_award) as direct_award_count,
    count_if(c.is_direct_award is not null) as known_method_count,
    count_if(c.is_amount_outlier) as outlier_count,
    sum(iff(c.is_amount_outlier, c.amount, 0)) as outlier_amount,
    min(c.award_date_utc) as first_award_utc,
    max(c.award_date_utc) as last_award_utc,
    max(c.last_seen_week_start) as seao_last_seen_week_start
from MARTS.DIM_ORGANISATION o
join MARTS.FCT_CONTRAT c using (organisation_key)
where o.organisation_key in (select organisation_key from picked)
group by all
"""

TOP_BUYERS = """
select organisation_key, buyer_name, count(*) as contract_count, sum(iff(is_amount_outlier, 0, amount)) as total_amount
from MARTS.FCT_CONTRAT
where organisation_key in (select organisation_key from picked)
group by 1, 2
qualify row_number() over (partition by organisation_key order by sum(iff(is_amount_outlier, 0, amount)) desc) <= 5
"""

OTHER_NAMES = """
select neq, name, name_type, is_current, start_date, end_date
from STAGING.STG_REQ__NOMS
where neq in (select organisation_key from picked)
"""

CONTRACTS = f"""
select contract_key, ocid, organisation_key, supplier_name, buyer_name, buyer_is_municipal, tender_title,
    main_procurement_category, procurement_method_details, is_direct_award, number_of_tenderers,
    award_amount, contract_amount, amount, amendment_count, is_amount_outlier, award_date_utc,
    contract_end_date_utc, seao_url
from MARTS.FCT_CONTRAT
where organisation_key in (select organisation_key from picked)
qualify row_number() over (partition by organisation_key order by award_date_utc desc nulls last)
    <= {CONTRACTS_PER_ORG}
"""

# Buyers are keyed by name: their SEAO ids are per buying unit and not stable (see fct_contrat).
BUYER_SELECTION = f"""
select buyer_name from MARTS.FCT_CONTRAT group by 1 order by sum(iff(is_amount_outlier, 0, amount)) desc nulls last limit {BUYERS}
"""

BUYER_STATS = """
select buyer_name, max(buyer_is_municipal) as is_municipal,
    count(*) as contract_count,
    sum(iff(is_amount_outlier, 0, amount)) as total_amount,
    count_if(is_direct_award) as direct_award_count,
    count_if(is_direct_award is not null) as known_method_count,
    sum(iff(is_direct_award and not is_amount_outlier, amount, 0)) as direct_award_amount,
    count(distinct organisation_key) as supplier_count,
    count_if(is_amount_outlier) as outlier_count,
    sum(iff(is_amount_outlier, amount, 0)) as outlier_amount,
    min(award_date_utc) as first_award_utc,
    max(award_date_utc) as last_award_utc
from MARTS.FCT_CONTRAT
where buyer_name in (select buyer_name from picked_buyers)
group by 1
"""

BUYER_YEARS = """
select buyer_name, year(convert_timezone('UTC', 'America/Toronto', award_date_utc)) as year,
    count(*) as contract_count, sum(iff(is_amount_outlier, 0, amount)) as total_amount,
    count_if(is_direct_award) as direct_award_count, sum(iff(is_direct_award and not is_amount_outlier, amount, 0)) as direct_award_amount
from MARTS.FCT_CONTRAT
where buyer_name in (select buyer_name from picked_buyers) and award_date_utc is not null
group by 1, 2
"""

BUYER_SUPPLIERS = """
select f.buyer_name, f.organisation_key, f.supplier_neq as neq, coalesce(o.name, max(f.supplier_name)) as name,
    count(*) as contract_count, sum(iff(f.is_amount_outlier, 0, f.amount)) as total_amount, count_if(f.is_direct_award) as direct_award_count
from MARTS.FCT_CONTRAT f
left join MARTS.DIM_ORGANISATION o using (organisation_key)
where f.buyer_name in (select buyer_name from picked_buyers)
group by f.buyer_name, f.organisation_key, f.supplier_neq, o.name
qualify row_number() over (partition by f.buyer_name order by sum(iff(f.is_amount_outlier, 0, f.amount)) desc nulls last) <= 10
"""

BUYER_CONTRACTS = f"""
select contract_key, ocid, organisation_key, supplier_neq, supplier_name, buyer_name, tender_title,
    main_procurement_category, is_direct_award, amount, amendment_count, is_amount_outlier, award_date_utc, seao_url
from MARTS.FCT_CONTRAT
where buyer_name in (select buyer_name from picked_buyers)
qualify row_number() over (partition by buyer_name order by award_date_utc desc nulls last) <= {CONTRACTS_PER_BUYER}
"""

LOBBYISTS = ["Julie Tremblay", "Marc-André Gagnon", "Sophie Bouchard", "Éric Lavoie", "Nadia Fortin",
             "Patrice Bélanger", "Isabelle Côté", "Mathieu Pelletier", "Catherine Roy", "Louis Morin"]
FIRMS = ["Cabinet Laurentides Affaires publiques", "Stratégies Saint-Laurent", "Groupe Conseil Boréal",
         "Relations gouvernementales Cap-Diamant", None, None]  # None = in-house lobbyist
SUBJECTS = [
    "Représentations concernant les orientations d'approvisionnement de {buyer} en matière de {cat}.",
    "Faire connaître l'offre de services de l'entreprise auprès de {buyer}.",
    "Obtenir une rencontre avec {buyer} au sujet d'un projet de {cat}.",
    "Représentations visant l'attribution d'un contrat ou d'une entente avec {buyer}.",
]
CATEGORIES = {"goods": "biens", "services": "services", "works": "travaux de construction"}


def connect():
    return snowflake.connector.connect(
        account=os.environ.get("SNOWFLAKE_ACCOUNT", "HLIGEJL-JAB17909"),
        user="VEILLE_GOUV_TRANSFORMER_SVC",
        authenticator="SNOWFLAKE_JWT",
        private_key_file=str(Path.home() / ".config/snowflake/transformer_rsa_key.p8"),
        role="VEILLE_GOUV_TRANSFORMER",
        warehouse="VEILLE_GOUV_WH",
        database="VEILLE_GOUV",
        schema="STAGING",  # temporary table "picked" lives here, for this session only
    )


def fetch(cur, sql):
    cur.execute(sql)
    cols = [d[0].lower() for d in cur.description]
    return [dict(zip(cols, row)) for row in cur.fetchall()]


def jsonable(v):
    if isinstance(v, date):
        return v.isoformat()
    if isinstance(v, Decimal):
        return int(v) if v == v.to_integral_value() else float(v)
    return v


def clean(rows):
    return [{k: jsonable(v) for k, v in r.items()} for r in rows]


def simulate_mandates(orgs, contracts_by_org, rng):
    mandates = []
    for org in orgs:
        contracts = [c for c in contracts_by_org.get(org["organisation_key"], []) if c["award_date_utc"]]
        if not contracts or rng.random() > 0.4:
            continue
        for i in range(rng.randint(1, 3)):
            target = rng.choice(contracts)
            award = date.fromisoformat(target["award_date_utc"][:10])
            start = award - timedelta(days=rng.randint(60, 400))
            by_name = rng.random() < 0.25  # linked by name similarity, no NEQ in the mandate
            firm = rng.choice(FIRMS)
            cat = CATEGORIES.get(target["main_procurement_category"], "services")
            mandates.append({
                "mandate_id": f"SIM-{org['neq'] or zlib.crc32(org['organisation_key'].encode())}-{i + 1}",
                "organisation_key": org["organisation_key"],
                "client_name": f"Groupe {max(org['name'].split()[:3], key=len).strip('.,').title()}" if by_name else org["name"],
                "client_neq": None if by_name else org["neq"],
                "link_method": "name" if by_name else "neq",
                "link_confidence": round(rng.uniform(0.78, 0.93), 2) if by_name else 1.0,
                "lobbyist_name": rng.choice(LOBBYISTS),
                "firm_name": firm,
                "mandate_type": "conseil" if firm else "entreprise",
                "institutions": sorted({target["buyer_name"]}
                                       | ({rng.choice(contracts)["buyer_name"]} if rng.random() < 0.4 else set())),
                "subject": rng.choice(SUBJECTS).format(buyer=target["buyer_name"].rstrip("."), cat=cat),
                "from_date": start.isoformat(),
                "to_date": min(start + timedelta(days=rng.randint(180, 540)), date(2026, 12, 1)).isoformat(),
                "source_url": "https://www.carrefourlobby.quebec/recherche-mandats",
                "is_simulated": True,
            })
    return mandates


def main():
    rng = random.Random(SEED)
    with connect() as conn:
        cur = conn.cursor()
        cur.execute(f"create temporary table picked as {SELECTION}")
        orgs = clean(fetch(cur, ORGANISATIONS))
        buyers = clean(fetch(cur, TOP_BUYERS))
        names = clean(fetch(cur, OTHER_NAMES))
        contracts = clean(fetch(cur, CONTRACTS))
        cur.execute(f"create temporary table picked_buyers as {BUYER_SELECTION}")
        buyer_rows = clean(fetch(cur, BUYER_STATS))
        buyer_years = clean(fetch(cur, BUYER_YEARS))
        buyer_suppliers = clean(fetch(cur, BUYER_SUPPLIERS))
        buyer_contracts = clean(fetch(cur, BUYER_CONTRACTS))

    by_key = {o["organisation_key"]: o for o in orgs}
    for o in orgs:
        o["top_buyers"], o["other_names"] = [], []
    for b in sorted(buyers, key=lambda b: -(b["total_amount"] or 0)):
        by_key[b["organisation_key"]]["top_buyers"].append(b)
    for n in names:
        if n["neq"] in by_key and n["name"] != by_key[n["neq"]]["name"]:
            by_key[n["neq"]]["other_names"].append(n)

    contracts_by_org = {}
    for c in contracts:
        contracts_by_org.setdefault(c["organisation_key"], []).append(c)
    mandates = simulate_mandates(orgs, contracts_by_org, rng)

    buyers = {b["buyer_name"]: {**b, "years": [], "top_suppliers": []} for b in buyer_rows}
    for y in sorted(buyer_years, key=lambda y: y["year"]):
        buyers[y["buyer_name"]]["years"].append(y)
    for sup in sorted(buyer_suppliers, key=lambda x: -(x["total_amount"] or 0)):
        buyers[sup["buyer_name"]]["top_suppliers"].append(sup)
    contracts_by_buyer = {}
    for c in buyer_contracts:
        contracts_by_buyer.setdefault(c["buyer_name"], []).append(c)

    OUT.mkdir(parents=True, exist_ok=True)
    outputs = [("organisations", orgs), ("contracts", contracts_by_org), ("buyers", list(buyers.values())),
               ("buyer_contracts", contracts_by_buyer), ("mandates", mandates)]
    for name, data in outputs:
        (OUT / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False))
    print(f"{len(orgs)} organisations, {len(contracts)} contracts, {len(buyers)} buyers, "
          f"{len(buyer_contracts)} buyer contracts, {len(mandates)} simulated mandates -> {OUT}")


if __name__ == "__main__":
    main()
