-- int_organisation__name_matches: every method except 'unmatched' resolves to a 10-digit NEQ, 'unmatched' to a
-- NAME: key; is_tiebreak_conflict is only true for the tie-break methods or unmatched.
select supplier_key, organisation_key, match_method
from {{ ref('int_organisation__name_matches') }}
where (match_method <> 'unmatched' and not regexp_like(organisation_key, '[0-9]{10}'))
    or (match_method = 'unmatched' and not startswith(organisation_key, 'NAME:'))
    or (is_tiebreak_conflict and match_method not in ('name_tiebreak_status', 'name_tiebreak_postal', 'unmatched'))
