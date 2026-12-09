-- 1 row = 1 organisation seen in a source: every SEAO supplier (party "supplier" or awarded) and every SEAO buyer
-- with at least one award (3.3), enriched with the REQ when its NEQ is known. One row per entity with role flags
-- (is_seao_supplier, is_seao_buyer): Hydro-Québec buys and supplies, one row (8811141181). The REQ alone does not create rows (2+ M companies, mostly
-- never seen in SEAO or lobbying); lobby organisations join the spine at step 4.
-- organisation_key comes from int_organisation__name_matches (step 3): the NEQ when SEAO gives it or when the
-- normalized name leads to one REQ NEQ (exact legal name, tie-break by status or postal code, other name confirmed
-- by postal code), else "NAME:" + normalized name (individuals, foreign suppliers, ambiguous names); NAME: records
-- that are the same firm (typo, same postal code) share the survivor's key (name_merge). Several SEAO supplier keys can share one organisation
-- (seao_key_count): seao_* fields come from the main one (the NEQ record first, then the one in the most cases);
-- counts are summed (seao_ocid_count can count a case twice when two merged spellings appear in it).
-- NEQs missing from the latest REQ ZIP (is_in_req = false) are kept with null req_* fields; once the REQ API
-- feeds stg_req__entreprises, they fill in here with no change to this model.
-- Buyers: organisation_key from int_organisation__buyer_matches (parent mapping by seed, then REQ name rules), the
-- same key space as suppliers. Buying units (directions, arrondissements) are mapped to their parent: no row of
-- their own, their name stays in fct_contrat.buyer_name. seao_buyer_* fields are computed from fct_contrat.

with suppliers as (
    select
        m.organisation_key,
        m.match_method,
        f.*
    from {{ ref('stg_seao__fournisseurs') }} as f
    inner join {{ ref('int_organisation__name_matches') }} as m on m.supplier_key = f.supplier_key
),

seao as (
    select
        organisation_key,
        count(*) as key_count,
        sum(name_count) as name_count,
        sum(ocid_count) as ocid_count,
        sum(award_count) as award_count,
        min(first_seen_week_start) as first_seen_week_start,
        max(last_seen_week_start) as last_seen_week_start
    from suppliers
    group by organisation_key
),

-- main SEAO record of each organisation: name and address shown
main as (
    select *
    from suppliers
    qualify row_number() over (
        partition by organisation_key
        order by match_method = 'neq' desc, ocid_count desc, last_seen_week_start desc, supplier_key
    ) = 1
),

-- SEAO buyers (awards only): counts over all buying units and spellings mapped to the organisation
buyers as (
    select
        buyer_organisation_key as organisation_key,
        count(distinct buyer_name) as name_count,
        count(distinct buyer_id) as id_count,
        count(*) as award_count,
        -- amount without the outliers (contract and award 100 times apart)
        sum(iff(is_amount_outlier, null, amount)) as amount,
        min(coalesce(award_date_utc, release_date_utc))::date as first_award_date,
        max(coalesce(award_date_utc, release_date_utc))::date as last_award_date
    from {{ ref('fct_contrat') }}
    group by buyer_organisation_key
),

-- buyer name shown: the parent name of the seed when the buyer is mapped, else the spelling with the most awards
buyer_main as (
    select
        f.buyer_organisation_key as organisation_key,
        coalesce(bm.parent_name, f.buyer_name) as name
    from {{ ref('fct_contrat') }} as f
    inner join {{ ref('int_organisation__buyer_matches') }} as bm on bm.buyer_name = f.buyer_name
    group by all
    qualify row_number() over (partition by f.buyer_organisation_key order by count(*) desc, name) = 1
),

spine as (
    select
        organisation_key,
        iff(startswith(organisation_key, 'NAME:'), null, organisation_key) as neq
    from (
        select organisation_key from seao
        union
        select organisation_key from buyers
        -- step 4: union the lobby organisation keys here
    )
),

req as (
    select *
    from {{ ref('stg_req__entreprises') }}
)

select
    s.organisation_key,
    s.neq,
    coalesce(r.display_name, main.name, bmain.name) as name,
    iff(r.display_name is not null, 'REQ', 'SEAO') as name_source,
    s.neq is not null as has_neq,
    r.neq is not null as is_in_req,
    seao.organisation_key is not null as is_seao_supplier,
    buyers.organisation_key is not null as is_seao_buyer,

    -- SEAO supplier (main record, its most recent case; counts over all merged records; 0 / null for buyers only)
    coalesce(seao.key_count, 0) as seao_key_count,
    main.name as seao_name,
    seao.name_count as seao_name_count,
    main.neq_raw as seao_neq_raw,
    main.locality as seao_locality,
    main.region as seao_region,
    main.postal_code as seao_postal_code,
    main.country as seao_country,
    seao.ocid_count as seao_ocid_count,
    seao.award_count as seao_award_count,
    seao.first_seen_week_start as seao_first_seen_week_start,
    seao.last_seen_week_start as seao_last_seen_week_start,

    -- SEAO buyer (null when the organisation never bought)
    bmain.name as seao_buyer_name,
    buyers.name_count as seao_buyer_name_count,
    buyers.id_count as seao_buyer_id_count,
    buyers.award_count as seao_buyer_award_count,
    buyers.amount as seao_buyer_amount,
    buyers.first_award_date as seao_buyer_first_award_date,
    buyers.last_award_date as seao_buyer_last_award_date,

    -- REQ (latest snapshot)
    r.legal_name as req_legal_name,
    r.status as req_status,
    r.is_active as req_is_active,
    r.status_date as req_status_date,
    r.registration_date as req_registration_date,
    r.incorporation_date as req_incorporation_date,
    r.is_bankrupt as req_is_bankrupt,
    r.legal_form as req_legal_form,
    r.legal_regime as req_legal_regime,
    r.employees_range as req_employees_range,
    r.activity_code as req_activity_code,
    r.activity as req_activity,
    r.activity_description as req_activity_description,
    r.address_line1 as req_address_line1,
    r.address_line2 as req_address_line2,
    r.address_line3 as req_address_line3,
    r.address_line4 as req_address_line4,
    r.snapshot_date as req_snapshot_date
from spine as s
left join seao on seao.organisation_key = s.organisation_key
left join main on main.organisation_key = s.organisation_key
left join buyers on buyers.organisation_key = s.organisation_key
left join buyer_main as bmain on bmain.organisation_key = s.organisation_key
left join req as r on r.neq = s.neq
