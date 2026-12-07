-- int_organisation__name_matches: 'neq' and 'name_exact' resolve to a 10-digit NEQ, 'unmatched' to a NAME: key.
select supplier_key, organisation_key, match_method
from {{ ref('int_organisation__name_matches') }}
where (match_method in ('neq', 'name_exact') and not regexp_like(organisation_key, '[0-9]{10}'))
    or (match_method = 'unmatched' and not startswith(organisation_key, 'NAME:'))
