-- normalize_name: comparison key for organisation names, same macro on SEAO and REQ names (step 3 entity resolution).
-- Upper case, accents removed, dots removed (S.E.N.C. -> SENC), "&" -> ET, any other non-alphanumeric run -> one space,
-- legal forms and articles removed as whole words, spaces collapsed and trimmed.
-- E.g. "Hydro-Québec" and "HYDRO QUEBEC" -> HYDRO QUEBEC; "Les Entreprises L'Écuyer & Fils ltée" -> ENTREPRISES ECUYER ET FILS.
-- Can return '' (e.g. "Inc."): callers decide the fallback.
-- Kept on purpose: SEP (consortiums registered as such), DE/DU/DES, ET.
{% macro normalize_name(col) -%}
    trim(regexp_replace(
        regexp_replace(
            ' ' || regexp_replace(
                replace(replace(replace(replace(
                    translate(upper({{ col }}), 'ÀÂÄÁÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕÚÙÛÜÝŸ', 'AAAAAACEEEEIIIINOOOOOUUUUYY'),
                    'Œ', 'OE'), 'Æ', 'AE'), '.', ''), '&', ' ET '),
                '[^A-Z0-9]+', ' '
            ) || ' ',
            ' ((INC|INCORPOREE|INCORPORATED|LTEE|LTD|LIMITED|LIMITEE|CORP|CORPORATION|SENC|SENCRL|SRL|SEC|ENR|CIE|LLC|LLP|ULC|LES|LE|LA|L|THE) )+',
            ' '
        ),
        ' +', ' '
    ))
{%- endmacro %}
