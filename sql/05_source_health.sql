-- 1.9 SOURCE_HEALTH: one row per source, health of its ingestion (read from RAW.INGESTION_LOG)
-- Expected cadence is defined here only; scripts/ingestion_checks.py reads it from this view.
-- Becomes a dbt model at étape 2 (with dbt run/test results added).
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;

CREATE OR REPLACE VIEW VEILLE_GOUV.MARTS.SOURCE_HEALTH AS
WITH cadence (source, expected_days, alert_after_days) AS (
  SELECT * FROM VALUES ('SEAO', 7, 10)
),
ok AS (
  SELECT source, file_name, loaded_at_utc, source_modified_utc, row_count, schema_hash,
         LAG(schema_hash) OVER (PARTITION BY source ORDER BY source_modified_utc, loaded_at_utc) AS prev_hash,
         ROW_NUMBER() OVER (PARTITION BY source ORDER BY source_modified_utc DESC, loaded_at_utc DESC) AS recency
  FROM VEILLE_GOUV.RAW.INGESTION_LOG
  WHERE status = 'OK'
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
  COALESCE(DATEDIFF('day', l.source_modified_utc, SYSDATE()) > c.alert_after_days, TRUE) AS is_late,
  l.row_count                                                    AS last_row_count,
  ROUND(v.avg_row_count_last_8)                                  AS avg_row_count_last_8,
  s.last_schema_change_file,
  COALESCE(e.errors_last_30_days, 0)                             AS errors_last_30_days,
  CASE
    WHEN e.last_error_at_utc > COALESCE(l.loaded_at_utc, '1900-01-01'::TIMESTAMP_NTZ) THEN 'ERROR'
    WHEN COALESCE(DATEDIFF('day', l.source_modified_utc, SYSDATE()) > c.alert_after_days, TRUE) THEN 'LATE'
    ELSE 'OK'
  END                                                            AS status
FROM cadence c
LEFT JOIN last_ok l        ON l.source = c.source
LEFT JOIN volumes v        ON v.source = c.source
LEFT JOIN schema_changes s ON s.source = c.source
LEFT JOIN errors e         ON e.source = c.source;

-- Read access for ingestion scripts (ingestion_checks.py)
GRANT USAGE ON SCHEMA VEILLE_GOUV.MARTS TO ROLE VEILLE_GOUV_LOADER;
GRANT SELECT ON VIEW VEILLE_GOUV.MARTS.SOURCE_HEALTH TO ROLE VEILLE_GOUV_LOADER;
