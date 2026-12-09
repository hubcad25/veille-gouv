-- 1 SEAO supplier key (stg_seao__fournisseurs) -> the organisation it belongs to (step 3 entity resolution).
-- Read by dim_organisation and fct_contrat, so resolution happens before the marts.
-- Suppliers without NEQ are resolved per normalized name (a "NAME: record": all spellings sharing the key get
-- the same result). SEAO postal codes of a record = every postal code of its suppliers and of their awards;
-- REQ postal codes = int_req__postal_codes (head office + establishments).
--   * 'neq': the supplier has a valid NEQ; organisation_key = that NEQ.
--   * 'name_exact': the normalized name (macro normalize_name) equals the normalized name of exactly one NEQ
--     in stg_req__noms (current and former names, all name types counted), and it is a legal name
--     (Nom / Dénomination sociale) of this NEQ.
--   * Several NEQs share the normalized name (any name type):
--       - 'name_tiebreak_status': exactly one of them has it as its current legal name and is registered (IM);
--       - 'name_tiebreak_postal': else, exactly one of them shares a postal code with the record.
--     When both rules give a NEQ and they differ (a name registered again under a new NEQ after the old one
--     was struck off, the postal code pointing to the old one), the record's dates decide: the NEQ registered
--     before the first award and still registered, or struck off after the last award (method of the rule that
--     gave it). If both or neither cover the whole period, no link: one record is not split between NEQs.
--   * 'other_name_postal': the name is only an "autre nom" of exactly one NEQ, confirmed by a common postal
--     code (registration status not required: Téluq, cégeps, band councils are "non immatriculés").
--     Without a postal code about a third of these links were wrong (3.2a sample), so they stay unmatched.
--   * 'name_current_legal' (3.3): public bodies only (the normalized name is also a SEAO buyer name), several NEQs
--     share the name and exactly one has it as its current legal name, registration not required (public bodies are
--     "non immatriculées"); applied when the rules above give nothing. Same rule as int_organisation__buyer_matches,
--     so a city seen as buyer and as supplier gets one key (Ville de Montréal: 8831854870, not the old 8811025574).
--   * Consortiums (Consortium, Groupement, coentreprise, SEP, JV, "A / B", "A + B", "A inc. et B") are not
--     linked to a member firm (other_name_postal, or a tie-break on another name type): they will be a
--     consortium -> member relation (step 4). A consortium's own legal name still matches.
--   * 'name_merge' (3.2e): records left without NEQ by the rules above that are the same firm under another
--     spelling (typo, suffix): a common SEAO postal code and JAROWINKLER_SIMILARITY >= 95 on the normalized names
--     (fuzzy join blocked by postal code). Consortiums, judges ("Honorable": every judge has the courthouse
--     address) and persons are excluded: one letter apart at the same address proves nothing for a person
--     (Michel / Michèle Girard); persons = int_seao__person_names. Pairs are also rejected when each name has
--     a word of 4+ letters the other lacks (another unit of the same city) or when one name only adds a country
--     (subsidiary: X / X Canada).
--     organisation_key = "NAME:" + the survivor's normalized name.
--     Survivor and no chaining: records are ranked by awards (desc), then normalized name (asc). A record is a hub
--     when none of its pairs ranks higher; a record merges into its best-ranked pair that is a hub, else it stays
--     on its own. Every merge is a direct pair with the survivor (A~B, B~C, A not~C with A on top: C stays alone).
--   * 'unmatched': anything else. organisation_key = "NAME:" + normalized name, so spellings that only differ
--     by case, accents, punctuation or legal form share one key (Hydro-Québec, HYDRO QUEBEC).
-- Investigation, rules and samples: docs/architecture/README.md ("Enquête 3.2b").
-- Materialized as a table in STAGING (the transformer role can only create in STAGING and MARTS).

with suppliers as (
    select
        supplier_key,
        neq,
        name,
        postal_code,
        award_count,
        first_seen_week_start,
        last_seen_week_start,
        coalesce(nullif({{ normalize_name('name') }}, ''), upper(name)) as normalized_name,
        regexp_like(
            upper(name),
            '(.*[^A-Z])?(CONSORTIUM|GROUPEMENT|CO-?ENTREPRISE|COENTREPRISE|SEP|JV|JOINT[ -]VENTURE)([^A-Z].*)?|.*[/+|].*|.* INC\\.? ET .*'
        ) as is_consortium_name
    from {{ ref('stg_seao__fournisseurs') }}
),

name_suppliers as (
    select *
    from suppliers
    where neq is null
),

awards as (
    select a.supplier_key, a.postal_code, a.award_date_utc
    from {{ ref('stg_seao__adjudications') }} as a
    inner join name_suppliers as s on s.supplier_key = a.supplier_key
),

-- 1 NAME: record (normalized name): consortium flag, period seen in SEAO
records as (
    select
        s.normalized_name,
        boolor_agg(s.is_consortium_name) as is_consortium,
        sum(s.award_count) as award_count,
        coalesce(min(a.first_award_date), min(s.first_seen_week_start)) as first_date,
        coalesce(max(a.last_award_date), max(s.last_seen_week_start)) as last_date
    from name_suppliers as s
    left join (
        select supplier_key, min(award_date_utc)::date as first_award_date, max(award_date_utc)::date as last_award_date
        from awards
        group by supplier_key
    ) as a on a.supplier_key = s.supplier_key
    group by s.normalized_name
),

seao_postal_codes as (
    select distinct normalized_name, postal_code
    from (
        select s.normalized_name, replace(upper(p.postal_code), ' ', '') as postal_code
        from name_suppliers as s
        inner join (
            select supplier_key, postal_code from name_suppliers
            union all
            select supplier_key, postal_code from awards
        ) as p on p.supplier_key = s.supplier_key
    )
    where regexp_like(postal_code, '[A-Z][0-9][A-Z][0-9][A-Z][0-9]')
),

-- normalized SEAO buyer names (public bodies), for name_current_legal
buyer_names as (
    select distinct coalesce(nullif({{ normalize_name('buyer_name') }}, ''), upper(buyer_name)) as normalized_name
    from {{ ref('stg_seao__contrats') }}
),

req_names as (
    select
        neq,
        is_legal_name,
        is_current,
        {{ normalize_name('name') }} as normalized_name
    from {{ ref('stg_req__noms') }}
    where normalized_name in (select normalized_name from name_suppliers)
),

req_keys as (
    select
        normalized_name,
        count(distinct neq) as req_neq_count,
        count(distinct iff(is_legal_name, neq, null)) as req_legal_neq_count,
        min(neq) as req_neq
    from req_names
    where normalized_name <> ''
    group by normalized_name
),

-- 1 (NAME: record, REQ NEQ) sharing the normalized name, for the records not resolved by name_exact
candidates as (
    select
        n.normalized_name,
        n.neq,
        k.req_neq_count,
        k.req_legal_neq_count,
        rec.is_consortium,
        rec.first_date,
        rec.last_date,
        boolor_agg(n.is_legal_name) as has_legal_name,
        boolor_agg(n.is_legal_name and n.is_current) as has_current_legal_name,
        any_value(e.is_active) as is_active,
        any_value(coalesce(e.registration_date, e.incorporation_date)) as registration_date,
        any_value(e.status_date) as status_date
    from req_names as n
    inner join req_keys as k on k.normalized_name = n.normalized_name
    inner join records as rec on rec.normalized_name = n.normalized_name
    left join {{ ref('stg_req__entreprises') }} as e on e.neq = n.neq
    where not (k.req_neq_count = 1 and k.req_legal_neq_count = 1)
    group by all
),

candidates_postal as (
    select
        c.*,
        exists (
            select 1
            from seao_postal_codes as sp
            inner join {{ ref('int_req__postal_codes') }} as rp on rp.postal_code = sp.postal_code
            where sp.normalized_name = c.normalized_name
                and rp.neq = c.neq
        ) as shares_postal_code,
        -- the NEQ existed during the whole SEAO period of the record
        coalesce(c.registration_date <= c.first_date, false)
        and (c.is_active or coalesce(c.status_date >= c.last_date, false)) as covers_period,
        b.normalized_name is not null as is_buyer_name
    from candidates as c
    left join buyer_names as b on b.normalized_name = c.normalized_name
),

tiebreaks as (
    select
        normalized_name,
        -- several NEQs: current legal name + registered
        iff(
            any_value(req_neq_count) >= 2 and count_if(has_current_legal_name and is_active) = 1,
            max(iff(has_current_legal_name and is_active, neq, null)),
            null
        ) as status_neq,
        -- several NEQs: common postal code (consortiums: their own legal name only)
        iff(
            any_value(req_neq_count) >= 2
            and count_if(shares_postal_code and (has_legal_name or not is_consortium)) = 1,
            max(iff(shares_postal_code and (has_legal_name or not is_consortium), neq, null)),
            null
        ) as postal_neq,
        -- only an "autre nom" of one NEQ: common postal code, no consortium
        iff(
            any_value(req_neq_count) = 1 and any_value(req_legal_neq_count) = 0
            and not any_value(is_consortium) and count_if(shares_postal_code) = 1,
            max(iff(shares_postal_code, neq, null)),
            null
        ) as other_name_neq,
        -- several NEQs, public body (also a SEAO buyer name): the only current legal name, registration not required
        iff(
            any_value(req_neq_count) >= 2 and count_if(has_current_legal_name) = 1
            and any_value(is_buyer_name),
            max(iff(has_current_legal_name, neq, null)),
            null
        ) as current_legal_neq
    from candidates_postal
    group by normalized_name
),

resolved_records as (
    select
        t.normalized_name,
        case
            when t.other_name_neq is not null then 'other_name_postal'
            when t.status_neq is not null and (t.postal_neq is null or t.postal_neq = t.status_neq)
                then 'name_tiebreak_status'
            when t.status_neq is null and t.postal_neq is not null then 'name_tiebreak_postal'
            -- conflict: the record's dates decide
            when cs.covers_period and not cp.covers_period then 'name_tiebreak_status'
            when cp.covers_period and not cs.covers_period then 'name_tiebreak_postal'
            when t.status_neq is null and t.postal_neq is null and t.current_legal_neq is not null
                then 'name_current_legal'
        end as match_method,
        t.status_neq,
        t.postal_neq,
        t.other_name_neq,
        t.current_legal_neq,
        t.status_neq <> t.postal_neq as is_tiebreak_conflict
    from tiebreaks as t
    left join candidates_postal as cs on cs.normalized_name = t.normalized_name and cs.neq = t.status_neq
    left join candidates_postal as cp on cp.normalized_name = t.normalized_name and cp.neq = t.postal_neq
),

-- 3.2e: NAME: records still without NEQ, merged with each other (same postal code + Jaro-Winkler >= 95)
merge_records as (
    select
        rec.normalized_name,
        row_number() over (order by rec.award_count desc, rec.normalized_name) as merge_rank
    from records as rec
    left join req_keys as k on k.normalized_name = rec.normalized_name
    left join resolved_records as r on r.normalized_name = rec.normalized_name
    left join {{ ref('int_seao__person_names') }} as p on p.normalized_name = rec.normalized_name
    where not coalesce(k.req_neq_count = 1 and k.req_legal_neq_count = 1, false)
        and r.match_method is null
        and not rec.is_consortium
        and p.normalized_name is null
        and not regexp_like(rec.normalized_name, '(.* )?HONORABLE( .*)?')
),

merge_candidates as (
    select distinct
        a.normalized_name,
        b.normalized_name as pair_name,
        ra.merge_rank,
        rb.merge_rank as pair_rank
    from seao_postal_codes as a
    inner join seao_postal_codes as b
        on b.postal_code = a.postal_code
        and b.normalized_name <> a.normalized_name
    inner join merge_records as ra on ra.normalized_name = a.normalized_name
    inner join merge_records as rb on rb.normalized_name = b.normalized_name
    where jarowinkler_similarity(a.normalized_name, b.normalized_name) >= 95
),

-- 1 (candidate pair, side, word, word of the other name): small cross product, one reading of merge_candidates
merge_pair_words as (
    select
        c.normalized_name,
        c.pair_name,
        c.merge_rank,
        c.pair_rank,
        n.index as side,
        w.value::string as word,
        replace(iff(n.index = 0, c.pair_name, c.normalized_name), ' ', '') as other_name_no_space,
        o.value::string as other_word
    from merge_candidates as c,
        lateral flatten(input => array_construct(c.normalized_name, c.pair_name)) as n,
        lateral split_to_table(n.value::string, ' ') as w,
        lateral split_to_table(iff(n.index = 0, c.pair_name, c.normalized_name), ' ') as o
),

-- words a name has and the other lacks: no word of the other name within Jaro-Winkler 85 (typo), not part of it
-- once spaces are removed (10X GENOMICS ~ 10XGENOMICS), numbers ignored (SEAO suffixes 1, 2, 08)
merge_words as (
    select
        normalized_name,
        pair_name,
        merge_rank,
        pair_rank,
        side,
        word,
        max(jarowinkler_similarity(word, other_word)) < 85
        and not regexp_like(word, '[0-9]+')
        and position(word in any_value(other_name_no_space)) = 0 as is_unmatched
    from merge_pair_words
    group by all
),

-- kept pairs. Rejected: each name has a word of 4+ letters the other lacks (another unit: VILLE DE MONTREAL
-- SERVICE DES FINANCES / SERVICE DE POLICE), or one name only adds a country (subsidiary: X / X CANADA, X USA),
-- unless it follows DE, DU, DES, OF (ASSOCIATION ... DU CANADA)
merge_pairs as (
    select normalized_name, pair_name, merge_rank, pair_rank
    from merge_words
    group by normalized_name, pair_name, merge_rank, pair_rank
    having not (
        (count_if(is_unmatched and side = 0 and length(word) >= 4) > 0
            and count_if(is_unmatched and side = 1 and length(word) >= 4) > 0)
        or count_if(
            is_unmatched
            and word in ('CANADA', 'USA', 'US', 'AMERICA', 'AMERICAS', 'INTERNATIONAL', 'INTL')
            and not regexp_like(' ' || iff(side = 0, normalized_name, pair_name) || ' ', '.* (DE|DU|DES|OF|OF THE) ' || word || ' .*')
        ) > 0
    )
),

merge_hubs as (
    select normalized_name
    from merge_pairs
    group by normalized_name
    having min(pair_rank) > min(merge_rank)
),

merges as (
    select p.normalized_name, p.pair_name as survivor_name
    from merge_pairs as p
    inner join merge_hubs as h on h.normalized_name = p.pair_name
    where p.pair_rank < p.merge_rank
    qualify row_number() over (partition by p.normalized_name order by p.pair_rank) = 1
),

matched as (
    select
        s.*,
        k.req_neq_count,
        case
            when s.neq is not null then 'neq'
            when k.req_neq_count = 1 and k.req_legal_neq_count = 1 then 'name_exact'
            when r.match_method is not null then r.match_method
            when mg.survivor_name is not null then 'name_merge'
            else 'unmatched'
        end as match_method,
        case
            when k.req_neq_count = 1 and k.req_legal_neq_count = 1 then k.req_neq
            when r.match_method = 'other_name_postal' then r.other_name_neq
            when r.match_method = 'name_tiebreak_status' then r.status_neq
            when r.match_method = 'name_tiebreak_postal' then r.postal_neq
            when r.match_method = 'name_current_legal' then r.current_legal_neq
        end as req_neq,
        mg.survivor_name,
        r.is_tiebreak_conflict
    from suppliers as s
    left join req_keys as k
        on k.normalized_name = s.normalized_name
        and s.neq is null
    left join resolved_records as r
        on r.normalized_name = s.normalized_name
        and s.neq is null
    left join merges as mg
        on mg.normalized_name = s.normalized_name
        and s.neq is null
)

select
    supplier_key,
    name as seao_name,
    normalized_name,
    case
        when match_method = 'neq' then neq
        when match_method = 'unmatched' then 'NAME:' || normalized_name
        when match_method = 'name_merge' then 'NAME:' || survivor_name
        else req_neq
    end as organisation_key,
    match_method,
    -- NAME: suppliers only: number of REQ NEQs whose normalized name (any type) equals this one (0 = none)
    iff(neq is null, coalesce(req_neq_count, 0), null) as req_candidate_count,
    -- NAME: suppliers only: the status and postal tie-breaks gave two different NEQs (resolved by dates or left unmatched)
    iff(neq is null, coalesce(is_tiebreak_conflict, false), null) as is_tiebreak_conflict
from matched
