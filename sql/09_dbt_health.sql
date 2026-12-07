-- 2.7 dbt health: each full `dbt build` writes one row in RAW.INGESTION_LOG (source = DBT) from the
-- on-run-end hook (dbt/macros/log_dbt_run.sql), read by MARTS.SOURCE_HEALTH like any source.
-- Only exception to "transformer reads RAW": INSERT on the log table, nothing else (no UPDATE,
-- no DELETE, no other RAW table).
USE ROLE ACCOUNTADMIN;

GRANT INSERT ON TABLE VEILLE_GOUV.RAW.INGESTION_LOG TO ROLE VEILLE_GOUV_TRANSFORMER;

-- Check
SHOW GRANTS ON TABLE VEILLE_GOUV.RAW.INGESTION_LOG;
