-- int_organisation__name_matches: every method except 'unmatched' and 'name_merge' resolves to a 10-digit NEQ,
-- 'unmatched' to its own NAME: key, 'name_merge' to another NAME: key whose survivor is itself 'unmatched';
-- is_tiebreak_conflict is only true for the tie-break methods or unmatched.
select supplier_key, normalized_name, organisation_key, match_method
from {{ ref('int_organisation__name_matches') }}
where (match_method not in ('unmatched', 'name_merge') and not regexp_like(organisation_key, '[0-9]{10}'))
    or (match_method = 'unmatched' and organisation_key <> 'NAME:' || normalized_name)
    or (match_method = 'name_merge' and (
        organisation_key = 'NAME:' || normalized_name
        or organisation_key not in (
            select organisation_key from {{ ref('int_organisation__name_matches') }} where match_method = 'unmatched'
        )
    ))
    or (is_tiebreak_conflict and match_method not in ('name_tiebreak_status', 'name_tiebreak_postal', 'unmatched'))
