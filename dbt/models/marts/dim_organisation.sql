-- 1 row = 1 organisation seen in a source: for now every SEAO supplier (party "supplier" or awarded),
-- enriched with the REQ when its NEQ is known. The REQ alone does not create rows (2+ M companies, mostly
-- never seen in SEAO or lobbying); lobby organisations join the spine at step 4.
-- organisation_key comes from int_organisation__name_matches (step 3): the NEQ when SEAO gives it or when the
-- normalized name leads to one REQ NEQ (exact legal name, tie-break by status or postal code, other name confirmed
-- by postal code), else "NAME:" + normalized name (individuals, foreign suppliers, ambiguous names). Several SEAO supplier keys can share one organisation
-- (seao_key_count): seao_* fields come from the main one (the NEQ record first, then the one in the most cases);
-- counts are summed (seao_ocid_count can count a case twice when two merged spellings appear in it).
-- NEQs missing from the latest REQ ZIP (is_in_req = false) are kept with null req_* fields; once the REQ API
-- feeds stg_req__entreprises, they fill in here with no change to this model.
-- Public buyers are not included yet (unstable SEAO ids, see fct_contrat).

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

spine as (
    select
        organisation_key,
        iff(startswith(organisation_key, 'NAME:'), null, organisation_key) as neq
    from seao
    -- step 4: union all the lobby organisation keys here
),

req as (
    select *
    from {{ ref('stg_req__entreprises') }}
)

select
    s.organisation_key,
    s.neq,
    coalesce(r.display_name, main.name) as name,
    iff(r.display_name is not null, 'REQ', 'SEAO') as name_source,
    s.neq is not null as has_neq,
    r.neq is not null as is_in_req,
    seao.organisation_key is not null as is_seao_supplier,

    -- SEAO (main record, its most recent case; counts over all merged records)
    seao.key_count as seao_key_count,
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
left join req as r on r.neq = s.neq
