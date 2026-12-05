-- CLQ (Carrefour Lobby Québec): file format, stage and raw tables
-- Source: internal JSON API of carrefourlobby.quebec, NOT authorized yet (terms of use art. 3.3,
-- see docs/sources/lobby.md). Until written authorization, only simulated loads from local
-- samples go in (source = 'CLQ_SIM' in INGESTION_LOG, files under clq_sim/<date>/); the tables
-- are truncated once, by admin, before the first real load.
-- RAW = as received: one JSON record per row, field names kept as each endpoint returns them
-- (mandates/recent and search use different names: unified in dbt, étape 2).
-- One snapshot per day (snapshot_date); staged files: clq/<date>/*.ndjson.gz (sim: clq_sim/<date>/).
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;
USE SCHEMA VEILLE_GOUV.RAW;

CREATE FILE FORMAT IF NOT EXISTS CLQ_NDJSON
  TYPE = JSON;

-- Named *_FILES like SEAO_FILES / REQ_FILES (a stage is not the STAGING schema)
CREATE STAGE IF NOT EXISTS CLQ_FILES
  FILE_FORMAT = CLQ_NDJSON
  DIRECTORY = (ENABLE = TRUE);  -- file list in Snowsight; refreshed by clq_sync.py

-- One row = one mandate (one version, e.g. 2600799v2) as returned by one endpoint
CREATE TABLE IF NOT EXISTS CLQ_MANDATES (
  data          VARIANT,
  endpoint      STRING COMMENT 'API endpoint the record comes from: mandates/recent | search',
  snapshot_date DATE,
  file_name     STRING,
  loaded_at_utc TIMESTAMP_NTZ
);

-- One row = one institution of the catalog (ministries, municipalities, agencies)
CREATE TABLE IF NOT EXISTS CLQ_INSTITUTIONS (
  data          VARIANT,
  snapshot_date DATE,
  file_name     STRING,
  loaded_at_utc TIMESTAMP_NTZ
);

-- Loader access (also covered by the FUTURE grants of 04_loader_role.sql; repeated, idempotent)
GRANT USAGE ON FILE FORMAT CLQ_NDJSON TO ROLE VEILLE_GOUV_LOADER;
GRANT READ, WRITE ON STAGE CLQ_FILES TO ROLE VEILLE_GOUV_LOADER;
GRANT SELECT, INSERT ON TABLE CLQ_MANDATES TO ROLE VEILLE_GOUV_LOADER;
GRANT SELECT, INSERT ON TABLE CLQ_INSTITUTIONS TO ROLE VEILLE_GOUV_LOADER;
