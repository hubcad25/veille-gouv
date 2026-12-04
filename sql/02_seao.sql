-- 1.2 SEAO: stage, file format and raw table
-- Stage renamed SEAO_STAGE → SEAO_FILES on 2026-12-04 (avoid confusion with the STAGING schema)
-- One row = one OCDS release (the weekly file exceeds the 16 MB VARIANT limit).
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;
USE SCHEMA VEILLE_GOUV.RAW;

CREATE FILE FORMAT IF NOT EXISTS SEAO_NDJSON
  TYPE = JSON;

CREATE STAGE IF NOT EXISTS SEAO_FILES
  FILE_FORMAT = SEAO_NDJSON
  DIRECTORY = (ENABLE = TRUE);  -- file list in Snowsight; refreshed by seao_sync.py

CREATE TABLE IF NOT EXISTS SEAO_WEEKLY (
  data      VARIANT,
  file_name STRING,
  loaded_at_utc TIMESTAMP_NTZ
);
