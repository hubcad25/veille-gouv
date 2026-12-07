-- int_req__postal_codes: every code is a Canadian postal code without space (A9A9A9).
select neq, postal_code
from {{ ref('int_req__postal_codes') }}
where not regexp_like(postal_code, '[A-Z][0-9][A-Z][0-9][A-Z][0-9]')
