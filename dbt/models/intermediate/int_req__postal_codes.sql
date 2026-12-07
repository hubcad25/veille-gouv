-- 1 row = 1 (NEQ, postal code) of the latest REQ snapshot: head office (stg_req__entreprises.address_line2..4)
-- and establishments (RAW.REQ_ESTABLISHMENT LIGN2..4_ADR). Canadian postal code taken at the end of an address
-- line, stored without space (H1J1Z1). Shared by the entity resolution steps that need a postal confirmation
-- (int_organisation__name_matches: name_tiebreak_postal, other_name_postal).
-- Table in STAGING: ~2 M NEQs, read several times per build.

with head_office as (
    select neq, 'head_office' as address_source, line
    from {{ ref('stg_req__entreprises') }}
        unpivot (line for line_name in (address_line2, address_line3, address_line4))
),

establishments as (
    select neq, 'establishment' as address_source, line
    from (
        select neq, lign2_adr, lign3_adr, lign4_adr
        from {{ source('req', 'req_establishment') }}
        where snapshot_date = (select max(snapshot_date) from {{ source('req', 'req_establishment') }})
    )
        unpivot (line for line_name in (lign2_adr, lign3_adr, lign4_adr))
),

codes as (
    select
        neq,
        address_source,
        replace(regexp_substr(upper(line), '[A-Z][0-9][A-Z] ?[0-9][A-Z][0-9]\\s*$'), ' ', '') as postal_code
    from (
        select * from head_office
        union all
        select * from establishments
    )
)

select
    neq,
    trim(postal_code) as postal_code,
    boolor_agg(address_source = 'head_office') as is_head_office,
    boolor_agg(address_source = 'establishment') as is_establishment
from codes
where postal_code is not null
group by neq, trim(postal_code)
