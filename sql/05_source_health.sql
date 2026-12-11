-- 1.9 SOURCE_HEALTH: one row per source, health of its ingestion (read from RAW.INGESTION_LOG)
-- Expected cadence is defined here only; scripts/ingestion_checks.py reads it from this view.
-- A "load" is one file (SEAO) or one snapshot of several files (REQ: req/<date>/, 6 CSV).
-- REQ is loaded by req_sync.yml when Données Québec shows a newer ZIP (about twice a month): LATE when
-- the publication loaded is older than alert_after_days OR when more than 2 % of recent SEAO supplier
-- NEQs are missing from it (unknown_neq_pct, 1.5a). Cadence was (30, 90) while the ZIP was fetched by hand.
-- CLQ (Carrefour Lobby): daily snapshot clq/<date>/ (several files). Its cadence row is commented
-- out until the API is authorized (otherwise CLQ shows LATE forever); simulated loads use
-- source = CLQ_SIM, deliberately absent from the cadence list. Activation: docs/sources/lobby.md.
-- DBT (2.7): one row per full dbt build, written by dbt's on-run-end hook (sql/09_dbt_health.sql);
-- runs after each SEAO sync, so same cadence. ERROR when the last build had a failing model or test.
-- Stays a SQL view, outside dbt: a broken dbt must not hide ingestion delays (plan, decision 6).
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;

CREATE OR REPLACE VIEW VEILLE_GOUV.MARTS.SOURCE_HEALTH AS
WITH cadence (source, expected_days, alert_after_days) AS (
  SELECT * FROM VALUES ('SEAO', 7, 10), ('REQ', 15, 21), ('DBT', 7, 10)
  -- , ('CLQ', 1, 3)  -- activate once the Carrefour Lobby API is authorized
),
loads AS (
  SELECT source,
         IFF(source IN ('REQ', 'CLQ'), REGEXP_SUBSTR(file_name, '^[a-z]+/[0-9-]+/'), file_name) AS file_name,
         MAX(loaded_at_utc) AS loaded_at_utc,
         MAX(source_modified_utc) AS source_modified_utc,
         SUM(row_count) AS row_count,
         IFF(COUNT(*) = 1, MAX(schema_hash), MD5(LISTAGG(schema_hash, ',') WITHIN GROUP (ORDER BY file_name))) AS schema_hash
  FROM VEILLE_GOUV.RAW.INGESTION_LOG
  WHERE status = 'OK'
  GROUP BY 1, 2
),
ok AS (
  SELECT source, file_name, loaded_at_utc, source_modified_utc, row_count, schema_hash,
         LAG(schema_hash) OVER (PARTITION BY source ORDER BY source_modified_utc, loaded_at_utc) AS prev_hash,
         ROW_NUMBER() OVER (PARTITION BY source ORDER BY source_modified_utc DESC, loaded_at_utc DESC) AS recency
  FROM loads
),
last_ok AS (
  SELECT * FROM ok WHERE recency = 1
),
volumes AS (
  SELECT source, AVG(row_count) AS avg_row_count_last_8 FROM ok WHERE recency <= 8 GROUP BY source
),
schema_changes AS (
  SELECT source, file_name AS last_schema_change_file
  FROM ok
  WHERE prev_hash IS NOT NULL AND schema_hash <> prev_hash
  QUALIFY ROW_NUMBER() OVER (PARTITION BY source ORDER BY source_modified_utc DESC, loaded_at_utc DESC) = 1
),
errors AS (
  SELECT source,
         COUNT_IF(loaded_at_utc >= DATEADD('day', -30, SYSDATE())) AS errors_last_30_days,
         MAX(loaded_at_utc) AS last_error_at_utc
  FROM VEILLE_GOUV.RAW.INGESTION_LOG
  WHERE status = 'ERROR'
  GROUP BY source
),
-- Share of recent SEAO supplier NEQs (releases of the last 90 days) missing from the latest REQ snapshot
seao_neq AS (
  SELECT DISTINCT TRIM(COALESCE(p.value:details:neq, p.value:details:NEQ)::STRING) AS supplier_neq
  FROM VEILLE_GOUV.RAW.SEAO_WEEKLY w, LATERAL FLATTEN(w.data:parties) p
  WHERE ARRAY_CONTAINS('supplier'::VARIANT, p.value:roles)
    AND TRY_TO_TIMESTAMP_TZ(w.data:date::STRING) >= DATEADD('day', -90, CURRENT_TIMESTAMP())
),
req_neq AS (
  SELECT DISTINCT NEQ AS req_neq FROM VEILLE_GOUV.RAW.REQ_COMPANY
  WHERE snapshot_date = (SELECT MAX(snapshot_date) FROM VEILLE_GOUV.RAW.REQ_COMPANY)
),
unknown_neq AS (
  SELECT 'REQ' AS source,
         ROUND(100 * COUNT_IF(req_neq IS NULL) / NULLIF(COUNT(*), 0), 2) AS unknown_neq_pct
  FROM seao_neq LEFT JOIN req_neq ON req_neq = supplier_neq
  WHERE supplier_neq <> ''
)
SELECT
  c.source,
  l.file_name                                                    AS last_ok_file,
  l.loaded_at_utc                                                AS last_ok_loaded_at_utc,
  CONVERT_TIMEZONE('UTC', 'America/Toronto', l.loaded_at_utc)    AS last_ok_loaded_at_local,
  l.source_modified_utc                                          AS last_source_modified_utc,
  DATEDIFF('day', l.source_modified_utc, SYSDATE())              AS days_since_last_source_file,
  c.expected_days,
  c.alert_after_days,
  COALESCE(DATEDIFF('day', l.source_modified_utc, SYSDATE()) > c.alert_after_days, TRUE)
    OR COALESCE(u.unknown_neq_pct > 2, FALSE)                    AS is_late,
  l.row_count                                                    AS last_row_count,
  ROUND(v.avg_row_count_last_8)                                  AS avg_row_count_last_8,
  s.last_schema_change_file,
  COALESCE(e.errors_last_30_days, 0)                             AS errors_last_30_days,
  u.unknown_neq_pct,
  CASE
    WHEN e.last_error_at_utc > COALESCE(l.loaded_at_utc, '1900-01-01'::TIMESTAMP_NTZ) THEN 'ERROR'
    WHEN COALESCE(DATEDIFF('day', l.source_modified_utc, SYSDATE()) > c.alert_after_days, TRUE)
      OR COALESCE(u.unknown_neq_pct > 2, FALSE) THEN 'LATE'
    ELSE 'OK'
  END                                                            AS status
FROM cadence c
LEFT JOIN last_ok l        ON l.source = c.source
LEFT JOIN volumes v        ON v.source = c.source
LEFT JOIN schema_changes s ON s.source = c.source
LEFT JOIN errors e         ON e.source = c.source
LEFT JOIN unknown_neq u    ON u.source = c.source;

-- Read access for ingestion scripts (ingestion_checks.py)
GRANT USAGE ON SCHEMA VEILLE_GOUV.MARTS TO ROLE VEILLE_GOUV_LOADER;
GRANT SELECT ON VIEW VEILLE_GOUV.MARTS.SOURCE_HEALTH TO ROLE VEILLE_GOUV_LOADER;
