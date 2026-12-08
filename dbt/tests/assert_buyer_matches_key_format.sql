-- int_organisation__buyer_matches: every method except 'unmatched' resolves to a 10-digit NEQ, 'unmatched' to a
-- NAME: key; seed_neq only for mapped buyers.
select buyer_name, organisation_key, match_method
from {{ ref('int_organisation__buyer_matches') }}
where (match_method <> 'unmatched' and not regexp_like(organisation_key, '[0-9]{10}'))
    or (match_method = 'unmatched' and not startswith(organisation_key, 'NAME:'))
    or (match_method = 'seed_neq' and not is_parent_mapped)
