-- 2.7 on-run-end hook: one RAW.INGESTION_LOG row per full `dbt build` (source = DBT), read by
-- MARTS.SOURCE_HEALTH (cadence 7 days). Partial runs (--select, dbt run, dbt test) are not logged.
-- status ERROR when a model or test errors or fails; warnings stay OK (counted in message).
-- row_count = models built. source_modified_utc = run time, so freshness = time since last build.
{% macro log_dbt_run(results) %}
  {% if execute and flags.WHICH == 'build' and not invocation_args_dict.get('select') %}
    {% set counts = {'pass': 0, 'warn': 0, 'error': 0, 'skip': 0} %}
    {% set failed = [] %}
    {% set models = [] %}
    {% for r in results %}
      {% set s = r.status | string | lower %}
      {% if s in ['error', 'fail', 'runtime error'] %}
        {% do counts.update({'error': counts['error'] + 1}) %}
        {% do failed.append(r.node.name) %}
      {% elif s == 'warn' %}
        {% do counts.update({'warn': counts['warn'] + 1}) %}
      {% elif s == 'skipped' %}
        {% do counts.update({'skip': counts['skip'] + 1}) %}
      {% else %}
        {% do counts.update({'pass': counts['pass'] + 1}) %}
        {% if r.node.resource_type == 'model' %}{% do models.append(r.node.name) %}{% endif %}
      {% endif %}
    {% endfor %}
    {% set message %}PASS={{ counts['pass'] }} WARN={{ counts['warn'] }} ERROR={{ counts['error'] }} SKIP={{ counts['skip'] }}{% if failed %} · {{ failed[:10] | join(', ') }}{% endif %}{% endset %}
    {% set sql %}
      INSERT INTO VEILLE_GOUV.RAW.INGESTION_LOG
        (loaded_at_utc, source, file_name, row_count, status, schema_hash, message, source_modified_utc)
      SELECT SYSDATE(), 'DBT', 'dbt/{{ run_started_at.strftime("%Y-%m-%d") }}/build_{{ invocation_id[:8] }}',
             {{ models | length }}, '{{ "ERROR" if failed else "OK" }}', NULL, '{{ message }}', SYSDATE()
    {% endset %}
    {% do run_query(sql) %}
  {% endif %}
{% endmacro %}
