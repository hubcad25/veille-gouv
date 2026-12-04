-- 1.4 Ingestion log: one row per loaded file, all sources
-- status: OK | SKIPPED (already loaded) | ERROR
-- schema_hash: MD5 of the file's unique JSON paths; changes when the source format changes
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;
USE SCHEMA VEILLE_GOUV.RAW;

CREATE TABLE IF NOT EXISTS INGESTION_LOG (
  loaded_at   TIMESTAMP_NTZ,
  source      STRING,
  file_name   STRING,
  row_count   NUMBER,
  status      STRING,
  schema_hash STRING,
  message     STRING
);
