-- 1 name of a company (legal name, other name, version), latest REQ snapshot only (decision 5).
-- Surprises in the 2026-11-16 snapshot (docs/sources/req.md):
--   * exact duplicate rows (232 NEQs with the same current name 2-3 times): removed by DISTINCT;
--   * 1 row shifted one column left (empty foreign-language field missing in the CSV): realigned.

with latest as (
    select *
    from {{ source('req', 'req_name') }}
    where snapshot_date = (select max(snapshot_date) from {{ source('req', 'req_name') }})
),

realigned as (
    select
        neq,
        nom_assuj as name,
        iff(is_shifted, null, nom_assuj_lang_etrng) as name_other_language,
        iff(is_shifted, nom_assuj_lang_etrng, stat_nom) as name_status_code,
        iff(is_shifted, stat_nom, typ_nom_assuj) as name_type_code,
        iff(is_shifted, typ_nom_assuj, dat_init_nom_assuj) as start_date,
        iff(is_shifted, dat_init_nom_assuj, dat_fin_nom_assuj) as end_date,
        snapshot_date
    from (
        select *, try_to_date(typ_nom_assuj) is not null as is_shifted
        from latest
    )
),

codes as (
    select typ_dom_val, cod_dom_val, val_dom_fran
    from {{ source('req', 'req_code_value') }}
    where snapshot_date = (select max(snapshot_date) from {{ source('req', 'req_code_value') }})
)

select distinct
    n.neq,
    n.name,
    n.name_other_language,
    n.name_type_code,
    t.val_dom_fran as name_type,
    n.name_status_code,
    s.val_dom_fran as name_status,
    n.name_status_code = 'V' as is_current,
    n.name_type_code in ('N', 'M') as is_legal_name,
    to_date(n.start_date) as start_date,
    to_date(n.end_date) as end_date,
    n.snapshot_date
from realigned as n
left join codes as t on t.typ_dom_val = 'TYP_NOM' and t.cod_dom_val = n.name_type_code
left join codes as s on s.typ_dom_val = 'STAT_NOM' and s.cod_dom_val = n.name_status_code
