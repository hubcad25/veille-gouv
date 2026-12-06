-- 1 distinct version of an OCDS release: (ocid, release_id, content) + first and last weekly file where it appears.
-- True duplicates (same ocid, same id, same content, republished in later weekly files) are collapsed here;
-- distinct contents of the same (ocid, release_id) are kept (e.g. ocds-ec9k95-1582757: award 26 100 $ then 22 600 $).
-- Surprises (docs/sources/seao.md, section "constaté au staging"):
--   * the release `id` and `date` are NOT the date of the change: SEAO republishes the same (ocid, id, date)
--     in later files with new content (amendments, new tag, new supplier). Only the file tells recency;
--   * `id` is a yyyymmddhhmmss timestamp, not zero-padded before 2024 (e.g. 2022315125935): never sort it as text;
--   * `date` switches notation ("...Z" before mid-2024, "...-04:00" after) and some old "Z" values are local time
--     mislabeled as UTC (4-5 h off); kept as published, converted to UTC as written;
--   * some versions differ only by the order of `parties` / `bids` arrays: kept as distinct versions.
-- File order = week in the file name, then load time (a republished week reloaded later sorts after the first load).

with releases as (
    select
        data:ocid::string as ocid,
        data:id::string as release_id,
        md5(to_json(data)) as content_hash,
        data,
        file_name,
        to_date(regexp_substr(file_name, 'hebdo_([0-9]{8})_', 1, 1, 'e'), 'YYYYMMDD') as file_week_start,
        regexp_substr(file_name, 'hebdo_[0-9]{8}_[0-9]{8}') || '|' || to_varchar(loaded_at_utc, 'YYYY-MM-DD HH24:MI:SS.FF3') as file_sort_key
    from {{ source('seao', 'seao_weekly') }}
)

select
    ocid,
    release_id,
    content_hash,
    convert_timezone('UTC', to_timestamp_tz(any_value(data:date::string)))::timestamp_ntz as release_date_utc,
    array_to_string(any_value(data:tag), ',') as release_tag,

    min_by(file_name, file_sort_key) as first_file_name,
    min(file_week_start) as first_seen_week_start,
    max_by(file_name, file_sort_key) as last_file_name,
    max(file_week_start) as last_seen_week_start,
    max(file_sort_key) as last_file_sort_key,
    count(*) as file_count,

    any_value(data) as data
from releases
group by ocid, release_id, content_hash
