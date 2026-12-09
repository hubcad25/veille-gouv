-- 1 row = 1 award of a SEAO case (ocid x award_id) in its current state: who (supplier, buyer), what,
-- how much (award, linked contract), direct award (gré à gré) or not.
-- Grain: each award has exactly one supplier and at most one contract, so this is "case x awarded supplier",
-- split by lot when the same supplier wins several awards of the same case (sum by organisation_key for totals).
-- Cases without any award (open or cancelled tenders, 1 469 orphan contracts) are not here.
-- is_direct_award comes from procurementMethodDetails, not procurementMethod: the code sometimes contradicts the
-- label (selective / open with "Contrat de gré à gré", docs/sources/seao.md). Null when the case has no tender method.
-- buyer_organisation_key is the resolved buyer (int_organisation__buyer_matches, 3.3): its SEAO ids are per buying
-- unit and not stable (3 304 ids for 2 094 names), so the name is resolved (parent mapping by seed, REQ name rules)
-- in the same key space as suppliers. buyer_id and buyer_name stay as published (the buying unit).
-- organisation_key is the resolved supplier (int_organisation__name_matches): an award published without NEQ
-- joins the NEQ organisation when its name matches exactly (match_method = 'name_exact'), through a tie-break
-- between several NEQs (name_tiebreak_status, name_tiebreak_postal) or an other name confirmed by postal code
-- (other_name_postal); an award of a NAME: record merged into another NAME: record (typo, same postal code) takes the
-- survivor's NAME: key (name_merge).

with adjudications as (
    select *
    from {{ ref('stg_seao__adjudications') }}
),

cases as (
    select *
    from {{ ref('stg_seao__contrats') }}
),

matches as (
    select *
    from {{ ref('int_organisation__name_matches') }}
),

buyer_matches as (
    select *
    from {{ ref('int_organisation__buyer_matches') }}
)

select
    a.ocid || '/' || a.award_id as contract_key,
    a.ocid,
    a.award_id,
    a.contract_id,

    -- who
    m.organisation_key,
    m.match_method,
    a.supplier_key as seao_supplier_key,
    a.supplier_neq,
    a.supplier_name,
    bm.organisation_key as buyer_organisation_key,
    bm.match_method as buyer_match_method,
    c.buyer_id,
    c.buyer_name,
    c.buyer_is_municipal,

    -- what
    c.tender_reference,
    c.tender_title,
    c.main_procurement_category,
    c.unspsc_code,
    c.unspsc_description,

    -- how
    c.procurement_method,
    c.procurement_method_details,
    c.procurement_method_rationale,
    case
        when c.procurement_method_details is null then null
        else c.procurement_method_details = 'Contrat de gré à gré'
    end as is_direct_award,
    c.number_of_tenderers,

    -- how much (CAD)
    a.award_amount,
    a.contract_amount,
    coalesce(a.contract_amount, a.award_amount) as amount,
    a.amendment_count,
    -- contract and award amounts 100 times apart (e.g. 6 G$ contract for a 26 778 $ award): kept, flagged
    coalesce(
        a.contract_amount > 100 * a.award_amount and a.award_amount > 0
        or a.award_amount > 100 * a.contract_amount and a.contract_amount > 0,
        false
    ) as is_amount_outlier,

    -- status and dates
    c.tender_status,
    a.award_status,
    a.contract_status,
    a.award_date_utc,
    a.contract_signed_date_utc,
    a.contract_end_date_utc,
    c.release_date_utc,
    c.award_count as case_award_count,
    a.first_seen_week_start,
    a.last_seen_week_start,
    c.seao_url
from adjudications as a
inner join cases as c on c.ocid = a.ocid
inner join matches as m on m.supplier_key = a.supplier_key
inner join buyer_matches as bm on bm.buyer_name = c.buyer_name
