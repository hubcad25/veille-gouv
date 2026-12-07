-- 1 award of a SEAO case in its current state (stg_seao__contrats), with its supplier and its contract.
-- Checked in the 2026-12-04 history: every award has exactly one supplier, award ids are unique within a case,
-- and each contract points to one award (contracts[].awardID), never two contracts per award.
-- Supplier resolution (awards[].suppliers[] only carries an id and a name):
--   1. the party of the same case with the same id, whatever its role (9 887 awarded suppliers are listed
--      as "tenderer" only, and 34 996 cases list the same supplier party twice: first one kept, supplier role first);
--   2. no such party (32 160 awards, 2024-09 onward and old cases): the id is "FO-" + NEQ since 2024-06-10,
--      so a 10-digit id gives the NEQ (always equal to the party NEQ when both exist, 256 412 awards);
--   3. else no NEQ: key on the name (individuals, foreign suppliers, old internal FO- numbers).
-- 2 awards have an empty supplier (id "FO-", no name, e.g. ocds-ec9k95-1594938, 11.9 M$): excluded.
-- Contracts whose awardID matches no award of the current state (1 469, 0.4% of contract amounts) are not here:
-- their supplier cannot be attributed (docs/sources/seao.md).

with cases as (
    select *
    from {{ ref('stg_seao__contrats') }}
),

awards as (
    select
        c.ocid,
        c.release_date_utc,
        c.first_seen_week_start,
        c.last_seen_week_start,
        a.index as award_index,
        a.value:id::string as award_id,
        a.value:status::string as award_status,
        a.value:value:amount::number(18, 2) as award_amount,
        convert_timezone('UTC', to_timestamp_tz(a.value:date::string))::timestamp_ntz as award_date_utc,
        a.value:suppliers[0]:id::string as supplier_seao_id,
        nullif(trim(a.value:suppliers[0]:name::string), '') as award_supplier_name
    from cases as c,
        lateral flatten(input => c.awards) as a
),

parties as (
    select
        c.ocid,
        p.value:id::string as party_id,
        nullif(trim(p.value:name::string), '') as name,
        nullif(trim(coalesce(p.value:details:neq, p.value:details:NEQ)::string), '') as neq_raw,
        array_to_string(p.value:roles, ',') as roles,
        p.value:address:streetAddress::string as street_address,
        p.value:address:locality::string as locality,
        p.value:address:region::string as region,
        p.value:address:postalCode::string as postal_code,
        p.value:address:countryName::string as country
    from cases as c,
        lateral flatten(input => c.parties) as p
    qualify row_number() over (
        partition by c.ocid, p.value:id::string
        order by array_contains('supplier'::variant, p.value:roles) desc, p.index
    ) = 1
),

contracts as (
    select
        c.ocid,
        k.value:awardID::string as award_id,
        k.value:id::string as contract_id,
        k.value:status::string as contract_status,
        k.value:value:amount::number(18, 2) as contract_amount,
        convert_timezone('UTC', to_timestamp_tz(k.value:dateSigned::string))::timestamp_ntz as contract_signed_date_utc,
        convert_timezone('UTC', to_timestamp_tz(k.value:period:endDate::string))::timestamp_ntz as contract_end_date_utc,
        coalesce(array_size(k.value:amendments), 0) as amendment_count
    from cases as c,
        lateral flatten(input => c.contracts) as k
),

resolved as (
    select
        a.*,
        p.party_id is not null as is_supplier_party_found,
        p.roles as supplier_party_roles,
        coalesce(a.award_supplier_name, p.name) as supplier_name,
        coalesce(
            p.neq_raw,
            iff(regexp_like(a.supplier_seao_id, 'FO-[0-9]{10}'), substr(a.supplier_seao_id, 4), null)
        ) as supplier_neq_raw,
        p.street_address,
        p.locality,
        p.region,
        p.postal_code,
        p.country
    from awards as a
    left join parties as p
        on p.ocid = a.ocid
        and p.party_id = a.supplier_seao_id
)

select
    r.ocid,
    r.award_id,
    r.award_index,
    r.award_status,
    r.award_amount,
    r.award_date_utc,

    {{ seao_supplier_key('r.supplier_neq_raw', 'r.supplier_name') }} as supplier_key,
    {{ valid_neq_or_null('r.supplier_neq_raw') }} as supplier_neq,
    r.supplier_neq_raw,
    r.supplier_name,
    r.supplier_seao_id,
    r.is_supplier_party_found,
    r.supplier_party_roles,
    r.street_address,
    r.locality,
    r.region,
    r.postal_code,
    r.country,

    k.contract_id,
    k.contract_status,
    k.contract_amount,
    k.contract_signed_date_utc,
    k.contract_end_date_utc,
    coalesce(k.amendment_count, 0) as amendment_count,

    r.release_date_utc,
    r.first_seen_week_start,
    r.last_seen_week_start
from resolved as r
left join contracts as k
    on k.ocid = r.ocid
    and k.award_id = r.award_id
where r.supplier_name is not null
    or r.supplier_neq_raw is not null
