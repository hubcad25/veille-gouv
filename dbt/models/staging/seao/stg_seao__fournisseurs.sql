-- 1 supplier: parties with role "supplier" in the current state of each case (stg_seao__contrats),
-- so suppliers removed by a later correction are not kept, plus every awarded supplier (stg_seao__adjudications):
-- 42 047 awards name a supplier that has no "supplier" party in its case (listed as "tenderer" only, or no party).
-- supplier_key = NEQ when it is a valid 10-digit NEQ, else "NAME:" + normalized name (upper case, single spaces);
-- same macro as stg_seao__adjudications, so every fct_contrat key exists here.
-- Name, address and SEAO id come from the most recent case where the supplier appears.
-- Surprises (docs/sources/seao.md):
--   * NEQ key renamed details.NEQ -> details.neq on 2024-06-10: merged;
--   * the SEAO party id is not a stable supplier id: before 2024-06-10 it is an internal number that changes
--     between cases (18 000+ NEQs have several ids); after, it is "FO-" + NEQ. Not used as key;
--   * placeholder NEQs ("0", "00000", 9 digits, 14 digits...) for individuals and foreign suppliers: neq is null,
--     the raw value is kept in neq_raw; several individuals share the id "FO-0", hence the name fallback;
--   * the same NEQ appears under several names (case, punctuation, renames): name_count;
--   * roles can be ["tenderer", "supplier"] (old format): filtered with array_contains;
--   * some names are mis-encoded (e.g. "BenoÃ®t"): kept as published.

with supplier_parties as (
    select
        c.ocid,
        c.first_seen_week_start,
        c.last_seen_week_start,
        to_varchar(c.last_seen_week_start, 'YYYYMMDD') || to_varchar(c.release_date_utc, 'YYYYMMDDHH24MISS') as recency,
        p.value:id::string as seao_party_id,
        trim(p.value:name::string) as name,
        nullif(trim(coalesce(p.value:details:neq, p.value:details:NEQ)::string), '') as neq_raw,
        p.value:address:streetAddress::string as street_address,
        p.value:address:locality::string as locality,
        p.value:address:region::string as region,
        p.value:address:postalCode::string as postal_code,
        p.value:address:countryName::string as country,
        null::string as award_id
    from {{ ref('stg_seao__contrats') }} as c,
        lateral flatten(input => c.parties) as p
    where array_contains('supplier'::variant, p.value:roles)
),

awarded_suppliers as (
    select
        ocid,
        first_seen_week_start,
        last_seen_week_start,
        to_varchar(last_seen_week_start, 'YYYYMMDD') || to_varchar(release_date_utc, 'YYYYMMDDHH24MISS') as recency,
        supplier_seao_id as seao_party_id,
        supplier_name as name,
        supplier_neq_raw as neq_raw,
        street_address,
        locality,
        region,
        postal_code,
        country,
        award_id
    from {{ ref('stg_seao__adjudications') }}
),

keyed as (
    select
        *,
        {{ valid_neq_or_null('neq_raw') }} as neq,
        {{ seao_supplier_key('neq_raw', 'name') }} as supplier_key
    from (
        select * from supplier_parties
        union all
        select * from awarded_suppliers
    )
)

select
    supplier_key,
    any_value(neq) as neq,
    max_by(name, recency) as name,
    count(distinct name) as name_count,
    max_by(neq_raw, recency) as neq_raw,
    max_by(seao_party_id, recency) as seao_party_id,
    max_by(street_address, recency) as street_address,
    max_by(locality, recency) as locality,
    max_by(region, recency) as region,
    max_by(postal_code, recency) as postal_code,
    max_by(country, recency) as country,
    count(distinct ocid) as ocid_count,
    count(distinct iff(award_id is not null, ocid || '/' || award_id, null)) as award_count,
    min(first_seen_week_start) as first_seen_week_start,
    max(last_seen_week_start) as last_seen_week_start
from keyed
group by supplier_key
