-- NEQ (Quebec enterprise number) must be exactly 10 digits where not null.
{% test valid_neq(model, column_name) %}
select {{ column_name }}
from {{ model }}
where {{ column_name }} is not null
  and not regexp_like({{ column_name }}, '[0-9]{10}')
{% endtest %}
