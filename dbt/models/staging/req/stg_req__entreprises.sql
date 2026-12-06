-- 1 company (NEQ), latest REQ snapshot only (decision 5), codes translated with REQ_CODE_VALUE.
-- All companies are kept, struck-off ones included (is_active = registered, COD_STAT_IMMAT = IM).
-- Individual businesses (IND) have no legal name in the open data (the person's name is removed):
-- display_name falls back to their other name ("autre nom"), and stays null for ~228k of them.
-- Surprise in the 2026-11-16 snapshot: 1 row shifted one column left from the address-exemption
-- flag onward (street in the flag column); realigned below (docs/sources/req.md).

with latest as (
    select
        * exclude (adr_domcl_adr_disp, adr_domcl_lign1_adr, adr_domcl_lign2_adr, adr_domcl_lign3_adr, adr_domcl_lign4_adr),
        iff(is_shifted, null, adr_domcl_adr_disp) as adr_domcl_adr_disp,
        iff(is_shifted, adr_domcl_adr_disp, adr_domcl_lign1_adr) as adr_domcl_lign1_adr,
        iff(is_shifted, adr_domcl_lign1_adr, adr_domcl_lign2_adr) as adr_domcl_lign2_adr,
        iff(is_shifted, adr_domcl_lign2_adr, adr_domcl_lign3_adr) as adr_domcl_lign3_adr,
        iff(is_shifted, adr_domcl_lign3_adr, adr_domcl_lign4_adr) as adr_domcl_lign4_adr
    from (
        select *, adr_domcl_adr_disp not in ('O', 'N') as is_shifted
        from {{ source('req', 'req_company') }}
        where snapshot_date = (select max(snapshot_date) from {{ source('req', 'req_company') }})
    )
),

codes as (
    select typ_dom_val, cod_dom_val, val_dom_fran
    from {{ source('req', 'req_code_value') }}
    where snapshot_date = (select max(snapshot_date) from {{ source('req', 'req_code_value') }})
),

-- Best name per NEQ: legal before other, current before former, then most recent
best_name as (
    select
        neq,
        name,
        is_legal_name
    from {{ ref('stg_req__noms') }}
    where name_status_code in ('V', 'A')
    qualify row_number() over (
        partition by neq
        order by is_legal_name desc, is_current desc, start_date desc nulls last, name
    ) = 1
)

select
    c.neq,
    iff(n.is_legal_name, n.name, null) as legal_name,
    n.name as display_name,

    c.cod_stat_immat as status_code,
    stat.val_dom_fran as status,
    c.cod_stat_immat = 'IM' as is_active,
    to_date(c.dat_stat_immat) as status_date,
    to_date(c.dat_immat) as registration_date,
    to_date(c.dat_consti) as incorporation_date,
    c.ind_fail = 'O' as is_bankrupt,

    c.cod_forme_juri as legal_form_code,
    form.val_dom_fran as legal_form,
    c.cod_regim_juri as legal_regime_code,
    regim.val_dom_fran as legal_regime,
    c.cod_intval_emplo_que as employees_range_code,
    emp.val_dom_fran as employees_range,

    c.cod_act_econ_cae as activity_code,
    act.val_dom_fran as activity,
    c.desc_act_econ_assuj as activity_description,
    c.cod_act_econ_cae2 as activity2_code,
    act2.val_dom_fran as activity2,
    c.desc_act_econ_assuj2 as activity2_description,

    c.adr_domcl_adr_disp = 'O' as is_address_exempt,
    c.adr_domcl_lign1_adr as address_line1,
    c.adr_domcl_lign2_adr as address_line2,
    c.adr_domcl_lign3_adr as address_line3,
    c.adr_domcl_lign4_adr as address_line4,

    c.snapshot_date
from latest as c
left join best_name as n on n.neq = c.neq
left join codes as stat on stat.typ_dom_val = 'STAT_IMMAT' and stat.cod_dom_val = c.cod_stat_immat
left join codes as form on form.typ_dom_val = 'FORM_JURI' and form.cod_dom_val = c.cod_forme_juri
left join codes as regim on regim.typ_dom_val = 'REGIM_JURI' and regim.cod_dom_val = c.cod_regim_juri
left join codes as emp on emp.typ_dom_val = 'INTVAL_EMPLO_QUE' and emp.cod_dom_val = c.cod_intval_emplo_que
left join codes as act on act.typ_dom_val = 'ACT_ECON' and act.cod_dom_val = c.cod_act_econ_cae
left join codes as act2 on act2.typ_dom_val = 'ACT_ECON' and act2.cod_dom_val = c.cod_act_econ_cae2
