-- SEAO supplier identity, shared by stg_seao__adjudications and stg_seao__fournisseurs so that
-- fct_contrat and dim_organisation always compute the same key.
-- valid_neq_or_null: the raw NEQ when it is exactly 10 digits, else null (placeholders "0", 9 or 14 digits...).
{% macro valid_neq_or_null(neq_raw) -%}
    iff(regexp_like({{ neq_raw }}, '[0-9]{10}'), {{ neq_raw }}, null)
{%- endmacro %}

-- seao_supplier_key: valid NEQ, else "NAME:" + normalized name (upper case, single spaces).
{% macro seao_supplier_key(neq_raw, name) -%}
    coalesce({{ valid_neq_or_null(neq_raw) }}, 'NAME:' || upper(regexp_replace({{ name }}, '\\s+', ' ')))
{%- endmacro %}
