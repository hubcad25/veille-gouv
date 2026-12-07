-- 1 SEAO supplier key (stg_seao__fournisseurs) -> the organisation it belongs to (step 3 entity resolution, easy pass).
-- Read by dim_organisation and fct_contrat, so resolution happens before the marts.
--   * match_method 'neq': the supplier has a valid NEQ; organisation_key = that NEQ.
--   * match_method 'name_exact': NAME: supplier whose normalized name (macro normalize_name) equals the normalized
--     name of exactly one NEQ in stg_req__noms (current and former names, all name types counted), and that name
--     is a legal name (Nom / Dénomination sociale) of this NEQ. organisation_key = that NEQ.
--     Matches through "Autre nom" only are left out: in a sample of 40, about a third were wrong (a foreign
--     software vendor matched to a struck-off dairy company's former trade name, persons matched to a
--     sole proprietorship), docs/sources/req.md.
--   * match_method 'unmatched': no NEQ, or several NEQ share the name (3.2b decides), or only other names match.
--     organisation_key = "NAME:" + normalized name, so spellings that only differ by case, accents, punctuation
--     or legal form share one key (Hydro-Québec, HYDRO QUEBEC).
-- Materialized as a table in STAGING (the transformer role can only create in STAGING and MARTS).

with suppliers as (
    select
        supplier_key,
        neq,
        name,
        coalesce(nullif({{ normalize_name('name') }}, ''), upper(name)) as normalized_name
    from {{ ref('stg_seao__fournisseurs') }}
),

req_names as (
    select
        neq,
        is_legal_name,
        {{ normalize_name('name') }} as normalized_name
    from {{ ref('stg_req__noms') }}
),

req_keys as (
    select
        normalized_name,
        count(distinct neq) as req_neq_count,
        count(distinct iff(is_legal_name, neq, null)) as req_legal_neq_count,
        min(neq) as req_neq
    from req_names
    where normalized_name <> ''
        and normalized_name in (select normalized_name from suppliers where neq is null)
    group by normalized_name
),

matched as (
    select
        s.*,
        r.req_neq_count,
        r.req_legal_neq_count,
        case
            when s.neq is not null then 'neq'
            when r.req_neq_count = 1 and r.req_legal_neq_count = 1 then 'name_exact'
            else 'unmatched'
        end as match_method,
        r.req_neq
    from suppliers as s
    left join req_keys as r
        on r.normalized_name = s.normalized_name
        and s.neq is null
)

select
    supplier_key,
    name as seao_name,
    normalized_name,
    case match_method
        when 'neq' then neq
        when 'name_exact' then req_neq
        else 'NAME:' || normalized_name
    end as organisation_key,
    match_method,
    -- NAME: suppliers only: number of REQ NEQs whose normalized name (any type) equals this one (0 = none)
    iff(neq is null, coalesce(req_neq_count, 0), null) as req_candidate_count
from matched
