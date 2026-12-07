-- 1 row = 1 organisation seen in a source: for now every SEAO supplier (party "supplier" or awarded),
-- enriched with the REQ when its NEQ is known. The REQ alone does not create rows (2+ M companies, mostly
-- never seen in SEAO or lobbying); lobby organisations join the spine at step 4.
-- organisation_key = NEQ (10 digits) when known, else "NAME:" + normalized SEAO name (individuals, foreign
-- suppliers, missing NEQ): those rows have no REQ fields and are not merged with a NEQ row of the same name.
-- NEQs missing from the latest REQ ZIP (is_in_req = false) are kept with null req_* fields; once the REQ API
-- feeds stg_req__entreprises, they fill in here with no change to this model.
-- Public buyers are not included yet (unstable SEAO ids, see fct_contrat).

with spine as (
    select supplier_key as organisation_key, neq
    from {{ ref('stg_seao__fournisseurs') }}
    -- step 4: union all the lobby organisation keys here
),

seao as (
    select *
    from {{ ref('stg_seao__fournisseurs') }}
),

req as (
    select *
    from {{ ref('stg_req__entreprises') }}
)

select
    s.organisation_key,
    s.neq,
    coalesce(r.display_name, seao.name) as name,
    iff(r.display_name is not null, 'REQ', 'SEAO') as name_source,
    s.neq is not null as has_neq,
    r.neq is not null as is_in_req,
    seao.supplier_key is not null as is_seao_supplier,

    -- SEAO (most recent case)
    seao.name as seao_name,
    seao.name_count as seao_name_count,
    seao.neq_raw as seao_neq_raw,
    seao.locality as seao_locality,
    seao.region as seao_region,
    seao.postal_code as seao_postal_code,
    seao.country as seao_country,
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
left join seao on seao.supplier_key = s.organisation_key
left join req as r on r.neq = s.neq
