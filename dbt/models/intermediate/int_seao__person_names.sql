-- 1 row = 1 normalized SEAO supplier name (suppliers without NEQ) that looks like a person (3.2e fix).
-- Read by int_organisation__name_matches: persons are never merged by name_merge (one letter apart at the same
-- address proves nothing: Michel / Michèle Girard, Georges Lapierre / Laperrière).
-- A spelling is a person when it has no company word (INC, LTEE, ENR, GROUPE, SERVICES, CONSTRUCTION, CENTRE,
-- CLINIQUE, SOCIETE, ASSOCIATION, COOP, CANADA, DESIGN...) and one of:
--   * 'title': a title or profession (Honorable, Me, Dr, M.D., ing., CPA, LL.B., notaire, avocat, designer...);
--   * 'comma': the "LASTNAME, FIRSTNAME" format (1 to 3 words on each side);
--   * 'first_name': 2 to 4 words starting with a known first name: first word after the comma of the
--     "LASTNAME, FIRSTNAME" SEAO names (all suppliers) (no company word, 3+ letters), plus the seed person_first_names.
-- A normalized name is a person when one of its spellings is (when in doubt, no merge).
-- Table in STAGING.

with suppliers as (
    select
        name,
        neq,
        coalesce(nullif({{ normalize_name('name') }}, ''), upper(name)) as normalized_name,
        -- upper case, no accents, no dots, any other non-alphanumeric run -> one space, padded with spaces
        ' ' || trim(regexp_replace(
            replace(translate(upper(name), 'ÀÂÄÁÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕÚÙÛÜÝŸ', 'AAAAAACEEEEIIIINOOOOOUUUUYY'), '.', ''),
            '[^A-Z0-9]+', ' '
        )) || ' ' as clean_name
    from {{ ref('stg_seao__fournisseurs') }}
),

spellings as (
    select
        *,
        regexp_instr(
            clean_name,
            ' (INC|INCORPOREE|INCORPORATED|LTEE|LTD|LIMITED|LIMITEE|CORP|CORPORATION|ENR|ENRG|SENC|SENCRL|SRL|SEC|CIE|CO|COMPANY|COMPAGNIE|LLC|LLP|ULC|PLC|GMBH|AG|SA|SAS|BV|AB'
            || '|GROUPE|GROUP|SERVICE|SERVICES|CONSTRUCTION|CONSTRUCTIONS|TRANSPORT|TRANSPORTS|CENTRE|CENTER|CLINIQUE|CLINIC'
            || '|SOCIETE|SOCIETY|ASSOCIATION|ASSOCIES|ASSOCIATES|ASSOCIATED|COOP|COOPERATIVE|ENTREPRISE|ENTREPRISES|INDUSTRIES'
            || '|INTERNATIONAL|CANADA|QUEBEC|SOLUTION|SOLUTIONS|SYSTEM|SYSTEMS|SYSTEMES|TECHNOLOGIE|TECHNOLOGIES|TECHNOLOGY'
            || '|CONSULTANTS|CONSULTING|EXPERTS|DESIGN|LABORATOIRE|LABORATOIRES|LABORATORY|LABORATORIES|MEDICAL|SCIENTIFIC|SCIENTIFIQUE'
            || '|DISTRIBUTION|DISTRIBUTIONS|PRODUCTS|PRODUITS|EQUIPEMENT|EQUIPEMENTS|EQUIPMENT|IMMOBILIER|GESTION|MANAGEMENT'
            || '|FONDATION|FOUNDATION|INSTITUT|INSTITUTE|UNIVERSITE|UNIVERSITY|COLLEGE|VILLE|MUNICIPALITE|MRC|MINISTERE|COMMISSION'
            || '|CONSEIL|CONSEILS|FIDUCIE|SUCCESSION|ATELIER|ATELIERS|STUDIO|STUDIOS|PRODUCTIONS|COMMUNICATIONS|MEDIA|MEDIAS'
            || '|AGENCE|AGENCY|CABINET|BUREAU|PARTNERS|PARTENAIRES|HOLDING|HOLDINGS|INVESTISSEMENTS|TRUST|FILS|SONS|FRERES|BROTHERS) '
        ) > 0
        or regexp_instr(clean_name, '[A-Z](INC|LTD|LTEE|LLC) ') > 0 as has_company_word,
        regexp_instr(
            clean_name,
            ' (HONORABLE|ME|MTRE|DR|DRE|MD|M D|MONSIEUR|MADAME|MME|MR|MRS|MS|AVOCAT|AVOCATE|NOTAIRE|NOTARY|ING|INGENIEUR|INGENIEURE'
            || '|CPA|LLB|PHD|ARCHITECTE|ARPENTEUR|ARPENTEURE|GEOMETRE|MEDECIN|PSYCHOLOGUE|DESIGNER|ECONOMISTE|CONSULTANT|CONSULTANTE'
            || '|TRADUCTEUR|TRADUCTRICE|FORMATEUR|FORMATRICE|FIDEICOMMIS|ARTISTE) '
        ) > 0 as has_person_title,
        regexp_like(name, '[^,0-9]+, *[^,0-9]+')
        and regexp_count(trim(split_part(name, ',', 1)), ' +') <= 2
        and regexp_count(trim(split_part(name, ',', 2)), ' +') <= 2 as is_comma_format
    from suppliers
),

-- known first names: the first word after the comma of "LASTNAME, FIRSTNAME" SEAO names, plus the seed
first_names as (
    select distinct regexp_substr(trim(first_part), '^[A-Z]+') as first_name
    from (
        select ' ' || trim(regexp_replace(
            replace(translate(upper(split_part(name, ',', 2)), 'ÀÂÄÁÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕÚÙÛÜÝŸ', 'AAAAAACEEEEIIIINOOOOOUUUUYY'), '.', ''),
            '[^A-Z0-9]+', ' '
        )) as first_part
        from spellings
        where is_comma_format and not has_company_word
    )
    where length(first_name) >= 3
    union
    select first_name from {{ ref('person_first_names') }}
),

person_spellings as (
    select
        s.normalized_name,
        case
            when s.has_person_title then 'title'
            when s.is_comma_format then 'comma'
            when f.first_name is not null and regexp_count(s.normalized_name, ' ') between 1 and 3 then 'first_name'
        end as person_rule
    from spellings as s
    left join first_names as f on f.first_name = split_part(s.normalized_name, ' ', 1)
    where s.neq is null
        and not s.has_company_word
)

select
    normalized_name,
    -- first rule that matched, in the order title, comma, first_name
    case min(case person_rule when 'title' then 1 when 'comma' then 2 else 3 end)
        when 1 then 'title'
        when 2 then 'comma'
        else 'first_name'
    end as person_rule,
    count(*) as person_spelling_count
from person_spellings
where person_rule is not null
group by normalized_name
