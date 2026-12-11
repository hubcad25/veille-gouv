-- 1.4 Ingestion log: one row per loaded file, all sources
-- status: OK | SKIPPED (already loaded) | ERROR | PURGED (was OK; rows deleted from RAW to reload, see message)
-- schema_hash: MD5 of the file's unique JSON paths; changes when the source format changes
-- Timestamps are stored in UTC (*_utc columns, written with SYSDATE()); display in local time with
-- CONVERT_TIMEZONE('UTC', 'America/Toronto', loaded_at_utc)
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;
USE SCHEMA VEILLE_GOUV.RAW;

CREATE TABLE IF NOT EXISTS INGESTION_LOG (
  loaded_at_utc       TIMESTAMP_NTZ,
  source              STRING,
  file_name           STRING,
  row_count           NUMBER,
  status              STRING,
  schema_hash         STRING,
  message             STRING,
  source_modified_utc TIMESTAMP_NTZ COMMENT 'Last modified date published by the source (CKAN last_modified); a newer value triggers a reload'
);
