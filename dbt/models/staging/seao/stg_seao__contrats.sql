-- 1 SEAO case (ocid: notice, award and contract together) in its current state = its most recent version.
-- Ordering decision: most recent = the version seen in the LATEST weekly file, then latest release date, then id.
-- Release `date` is not used first because it is the original publication date, frozen across updates
-- (see stg_seao__versions); date-first picked a stale version for 67 ocids (e.g. a bare "tender" release
-- dated after the updates that superseded it). In the 2026-12-04 history, each ocid has exactly one version
-- in its latest file, so the tie-breakers never decide.
-- Amounts are summed over all awards / contracts of the case (cancelled ones included; statuses are listed).
-- All amounts are in CAD (currency is CAD or missing). Pre-2024-06-10 field names are merged
-- (Municipal/municipal, durationInDays/durationInDay).
-- awards, contracts and parties are kept as VARIANT for the marts (several suppliers per case are possible).

with versions as (
    select
        *,
        count(*) over (partition by ocid) as version_count,
        min(first_seen_week_start) over (partition by ocid) as ocid_first_seen_week_start
    from {{ ref('stg_seao__versions') }}
),

current_versions as (
    select *
    from versions
    qualify row_number() over (
        partition by ocid
        order by last_file_sort_key desc, release_date_utc desc, try_to_number(release_id) desc, content_hash
    ) = 1
),

buyers as (
    select
        v.ocid,
        coalesce(p.value:details:municipal, p.value:details:Municipal)::string = '1' as buyer_is_municipal
    from current_versions as v,
        lateral flatten(input => v.data:parties) as p
    where array_contains('buyer'::variant, p.value:roles)
    qualify row_number() over (partition by v.ocid order by p.index) = 1
),

awards as (
    select
        v.ocid,
        count(*) as award_count,
        sum(a.value:value:amount::number(18, 2)) as award_amount,
        max(convert_timezone('UTC', to_timestamp_tz(a.value:date::string))::timestamp_ntz) as award_date_utc,
        listagg(distinct a.value:status::string, ',') within group (order by a.value:status::string) as award_statuses
    from current_versions as v,
        lateral flatten(input => v.data:awards) as a
    group by v.ocid
),

contracts as (
    select
        v.ocid,
        count(*) as contract_count,
        sum(c.value:value:amount::number(18, 2)) as contract_amount,
        min(convert_timezone('UTC', to_timestamp_tz(c.value:dateSigned::string))::timestamp_ntz) as contract_signed_date_utc,
        max(convert_timezone('UTC', to_timestamp_tz(c.value:period:endDate::string))::timestamp_ntz) as contract_end_date_utc,
        listagg(distinct c.value:status::string, ',') within group (order by c.value:status::string) as contract_statuses,
        sum(coalesce(array_size(c.value:amendments), 0)) as amendment_count
    from current_versions as v,
        lateral flatten(input => v.data:contracts) as c
    group by v.ocid
),

suppliers as (
    select
        v.ocid,
        count(*) as supplier_count
    from current_versions as v,
        lateral flatten(input => v.data:parties) as p
    where array_contains('supplier'::variant, p.value:roles)
    group by v.ocid
)

select
    v.ocid,
    v.release_id,
    v.release_date_utc,
    v.release_tag,
    v.content_hash,
    v.version_count,
    v.ocid_first_seen_week_start as first_seen_week_start,
    v.last_seen_week_start,
    v.last_file_name,

    v.data:buyer:id::string as buyer_id,
    v.data:buyer:name::string as buyer_name,
    b.buyer_is_municipal,

    v.data:tender:id::string as tender_reference,
    v.data:tender:title::string as tender_title,
    v.data:tender:status::string as tender_status,
    v.data:tender:procurementMethod::string as procurement_method,
    replace(v.data:tender:procurementMethodDetails::string, '’', '''') as procurement_method_details,
    v.data:tender:procurementMethodRationale::string as procurement_method_rationale,
    v.data:tender:mainProcurementCategory::string as main_procurement_category,
    array_to_string(v.data:tender:additionalProcurementCategories, ', ') as additional_procurement_categories,
    v.data:tender:items[0]:classification:id::string as unspsc_code,
    v.data:tender:items[0]:classification:description::string as unspsc_description,
    convert_timezone('UTC', to_timestamp_tz(v.data:tender:tenderPeriod:startDate::string))::timestamp_ntz as tender_start_date_utc,
    convert_timezone('UTC', to_timestamp_tz(v.data:tender:tenderPeriod:endDate::string))::timestamp_ntz as tender_end_date_utc,
    coalesce(v.data:tender:tenderPeriod:durationInDay, v.data:tender:tenderPeriod:durationInDays)::int as tender_duration_days,
    v.data:tender:numberOfTenderers::int as number_of_tenderers,
    v.data:tender:documents[0]:url::string as seao_url,

    coalesce(a.award_count, 0) as award_count,
    a.award_amount,
    a.award_date_utc,
    a.award_statuses,
    coalesce(c.contract_count, 0) as contract_count,
    c.contract_amount,
    c.contract_signed_date_utc,
    c.contract_end_date_utc,
    c.contract_statuses,
    coalesce(c.amendment_count, 0) as amendment_count,
    coalesce(s.supplier_count, 0) as supplier_count,

    v.data:awards as awards,
    v.data:contracts as contracts,
    v.data:parties as parties
from current_versions as v
left join buyers as b on b.ocid = v.ocid
left join awards as a on a.ocid = v.ocid
left join contracts as c on c.ocid = v.ocid
left join suppliers as s on s.ocid = v.ocid
