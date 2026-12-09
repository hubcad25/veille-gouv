-- 1 SEAO buyer name (as published in stg_seao__contrats.buyer_name) -> the organisation it belongs to (step 3, 3.3).
-- Buyers have no NEQ in SEAO and their ids (OP-<n>) are per buying unit and not stable, so the name is the key.
-- Same key space as suppliers (int_organisation__name_matches): a buyer and a supplier that are the same body share
-- one dim_organisation row (e.g. Hydro-Québec, NEQ 8811141181).
--   1. Parent mapping (seed seao_buyer_parents): a buying unit (direction, service, arrondissement, sigle added) or a
--      renamed ministry is replaced by its parent organisation. Exact rows win over prefix rows, then the longest
--      pattern. A prefix matches whole words only (pattern = name, or name starts with pattern + ' ').
--      'seed_neq': the seed gives the NEQ itself (verified by hand in the REQ: autre nom, homonym NEQs).
--   2. 'name_exact': the (parent) normalized name equals the normalized name of exactly one REQ NEQ (all name types,
--      current and former) and it is a legal name of this NEQ (same rule as suppliers, 3.2a).
--   3. 'name_current_legal': several NEQs share the normalized name and exactly one has it as its current legal
--      name. Unlike the supplier tie-break (name_tiebreak_status), registration (IM) is not required: public bodies
--      are "non immatriculées" (NI). Ex. Ville de Montréal: old NEQ 8811025574 (former name), current 8831854870.
--   4. 'supplier_resolution': the normalized name is a NAME: supplier record resolved to a NEQ by
--      int_organisation__name_matches (tie-break by postal code, other name + postal code).
--   5. 'name_merge' (3.2e): the normalized name is a NAME: supplier record merged into another NAME: record
--      (int_organisation__name_matches): the buyer takes the survivor's NAME: key, so both roles keep one key.
--   6. 'unmatched': "NAME:" + normalized name (the same key as an unmatched supplier with that name).
-- Not merged on purpose: CISSS / CIUSSS into Santé Québec (8879690699 lists them as other names since 2024, but
-- their older contracts belong to the then-separate establishments, which keep their own NEQ or NAME: key).
-- Materialized as a table in STAGING (the transformer role can only create in STAGING and MARTS).

with buyers as (
    select
        buyer_name,
        count(distinct buyer_id) as buyer_id_count,
        coalesce(nullif({{ normalize_name('buyer_name') }}, ''), upper(buyer_name)) as buyer_normalized_name
    from {{ ref('stg_seao__contrats') }}
    group by buyer_name
),

parents as (
    select
        b.buyer_name,
        p.buyer_name_pattern,
        p.parent_name,
        p.parent_neq::string as parent_neq
    from buyers as b
    inner join {{ ref('seao_buyer_parents') }} as p
        on (p.match_type = 'exact' and b.buyer_normalized_name = p.buyer_name_pattern)
        or (
            p.match_type = 'prefix'
            and (b.buyer_normalized_name = p.buyer_name_pattern or startswith(b.buyer_normalized_name, p.buyer_name_pattern || ' '))
        )
    qualify row_number() over (
        partition by b.buyer_name
        order by p.match_type = 'exact' desc, length(p.buyer_name_pattern) desc
    ) = 1
),

mapped as (
    select
        b.buyer_name,
        b.buyer_id_count,
        b.buyer_normalized_name,
        p.buyer_name_pattern as parent_pattern,
        p.parent_name,
        p.parent_neq,
        coalesce({{ normalize_name('p.parent_name') }}, b.buyer_normalized_name) as normalized_name
    from buyers as b
    left join parents as p on p.buyer_name = b.buyer_name
),

req_names as (
    select
        neq,
        is_legal_name,
        is_current,
        {{ normalize_name('name') }} as normalized_name
    from {{ ref('stg_req__noms') }}
    where normalized_name in (select normalized_name from mapped)
),

req_keys as (
    select
        normalized_name,
        count(distinct neq) as req_neq_count,
        count(distinct iff(is_legal_name, neq, null)) as req_legal_neq_count,
        count(distinct iff(is_legal_name and is_current, neq, null)) as req_current_legal_neq_count,
        min(neq) as req_neq,
        min(iff(is_legal_name and is_current, neq, null)) as req_current_legal_neq
    from req_names
    group by normalized_name
),

-- NAME: supplier records resolved to a NEQ by name, or merged into another NAME: record (one result per normalized name)
supplier_resolutions as (
    select
        normalized_name,
        any_value(organisation_key) as organisation_key,
        boolor_agg(match_method = 'name_merge') as is_name_merge
    from {{ ref('int_organisation__name_matches') }}
    where match_method not in ('neq', 'unmatched')
    group by normalized_name
),

matched as (
    select
        m.*,
        case
            when m.parent_neq is not null then 'seed_neq'
            when k.req_neq_count = 1 and k.req_legal_neq_count = 1 then 'name_exact'
            when k.req_neq_count >= 2 and k.req_current_legal_neq_count = 1 then 'name_current_legal'
            when s.is_name_merge then 'name_merge'
            when s.organisation_key is not null then 'supplier_resolution'
            else 'unmatched'
        end as match_method,
        case
            when m.parent_neq is not null then m.parent_neq
            when k.req_neq_count = 1 and k.req_legal_neq_count = 1 then k.req_neq
            when k.req_neq_count >= 2 and k.req_current_legal_neq_count = 1 then k.req_current_legal_neq
            when s.organisation_key is not null then s.organisation_key
            else 'NAME:' || m.normalized_name
        end as organisation_key
    from mapped as m
    left join req_keys as k on k.normalized_name = m.normalized_name
    left join supplier_resolutions as s on s.normalized_name = m.normalized_name
)

select
    buyer_name,
    buyer_normalized_name,
    buyer_id_count,
    parent_pattern,
    parent_name,
    parent_pattern is not null as is_parent_mapped,
    normalized_name,
    organisation_key,
    match_method
from matched
