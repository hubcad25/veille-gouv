-- Each award and contract amount of the current state of a case must be >= 0
-- (the sums in stg_seao__contrats could hide a negative line).
select c.ocid, 'award' as line_type, a.value:value:amount::number(18, 2) as amount
from {{ ref('stg_seao__contrats') }} as c,
    lateral flatten(input => c.awards) as a
where a.value:value:amount::number(18, 2) < 0

union all

select c.ocid, 'contract' as line_type, k.value:value:amount::number(18, 2) as amount
from {{ ref('stg_seao__contrats') }} as c,
    lateral flatten(input => c.contracts) as k
where k.value:value:amount::number(18, 2) < 0
