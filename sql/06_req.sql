-- 1.5a REQ (Registre des entreprises): file format, stage and raw tables
-- Source: open-data ZIP of 6 CSV (UTF-8 with BOM, comma, optional double quotes, header row).
-- RAW = as received: source column names kept, all STRING; one full snapshot per load (snapshot_date).
USE ROLE ACCOUNTADMIN;
USE WAREHOUSE VEILLE_GOUV_WH;
USE SCHEMA VEILLE_GOUV.RAW;

CREATE FILE FORMAT IF NOT EXISTS REQ_CSV
  TYPE = CSV
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = TRUE
  ENCODING = 'UTF8';

CREATE STAGE IF NOT EXISTS REQ_FILES
  FILE_FORMAT = REQ_CSV
  DIRECTORY = (ENABLE = TRUE);  -- file list in Snowsight; refreshed by req_load.py

-- Entreprise.csv
CREATE TABLE IF NOT EXISTS REQ_COMPANY (
  NEQ                      STRING,
  IND_FAIL                 STRING,
  DAT_IMMAT                STRING,
  COD_REGIM_JURI           STRING,
  COD_INTVAL_EMPLO_QUE     STRING,
  DAT_CESS_PREVU           STRING,
  COD_STAT_IMMAT           STRING,
  COD_FORME_JURI           STRING,
  DAT_STAT_IMMAT           STRING,
  COD_REGIM_JURI_CONSTI    STRING,
  DAT_DEPO_DECLR           STRING,
  AN_DECL                  STRING,
  AN_PROD                  STRING,
  DAT_LIMIT_PROD           STRING,
  AN_PROD_PRE              STRING,
  DAT_LIMIT_PROD_PRE       STRING,
  DAT_MAJ_INDEX_NOM        STRING,
  COD_ACT_ECON_CAE         STRING,
  NO_ACT_ECON_ASSUJ        STRING,
  DESC_ACT_ECON_ASSUJ      STRING,
  COD_ACT_ECON_CAE2        STRING,
  NO_ACT_ECON_ASSUJ2       STRING,
  DESC_ACT_ECON_ASSUJ2     STRING,
  NOM_LOCLT_CONSTI         STRING,
  DAT_CONSTI               STRING,
  IND_CONVEN_UNMN_ACTNR    STRING,
  IND_RET_TOUT_POUVR       STRING,
  IND_LIMIT_RESP           STRING,
  DAT_DEB_RESP             STRING,
  DAT_FIN_RESP             STRING,
  OBJET_SOC                STRING,
  NO_MTR_VOLONT            STRING,
  ADR_DOMCL_ADR_DISP       STRING,
  ADR_DOMCL_LIGN1_ADR      STRING,
  ADR_DOMCL_LIGN2_ADR      STRING,
  ADR_DOMCL_LIGN3_ADR      STRING,
  ADR_DOMCL_LIGN4_ADR      STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);

-- Nom.csv
CREATE TABLE IF NOT EXISTS REQ_NAME (
  NEQ                      STRING,
  NOM_ASSUJ                STRING,
  NOM_ASSUJ_LANG_ETRNG     STRING,
  STAT_NOM                 STRING,
  TYP_NOM_ASSUJ            STRING,
  DAT_INIT_NOM_ASSUJ       STRING,
  DAT_FIN_NOM_ASSUJ        STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);

-- Etablissements.csv
CREATE TABLE IF NOT EXISTS REQ_ESTABLISHMENT (
  NEQ                      STRING,
  NO_SUF_ETAB              STRING,
  IND_ETAB_PRINC           STRING,
  IND_SALON_BRONZ          STRING,
  IND_VENTE_TABAC_DETL     STRING,
  IND_DISP                 STRING,
  LIGN1_ADR                STRING,
  LIGN2_ADR                STRING,
  LIGN3_ADR                STRING,
  LIGN4_ADR                STRING,
  COD_ACT_ECON             STRING,
  DESC_ACT_ECON_ETAB       STRING,
  NO_ACT_ECON_ETAB         STRING,
  COD_ACT_ECON2            STRING,
  DESC_ACT_ECON_ETAB2      STRING,
  NO_ACT_ECON_ETAB2        STRING,
  NOM_ETAB                 STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);

-- FusionScissions.csv
CREATE TABLE IF NOT EXISTS REQ_MERGER_SPLIT (
  NEQ                      STRING,
  NEQ_ASSUJ_REL            STRING,
  DENOMN_SOC               STRING,
  COD_RELA_ASSUJ           STRING,
  DAT_EFCTVT               STRING,
  IND_DISP                 STRING,
  LIGN1_ADR                STRING,
  LIGN2_ADR                STRING,
  LIGN3_ADR                STRING,
  LIGN4_ADR                STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);

-- ContinuationsTransformations.csv
CREATE TABLE IF NOT EXISTS REQ_CONTINUATION_TRANSFORMATION (
  NEQ                      STRING,
  COD_TYP_CHANG            STRING,
  COD_REGIM_JURI           STRING,
  AUTR_REGIM_JURI          STRING,
  NOM_LOCLT                STRING,
  DAT_EFCTVT               STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);

-- DomaineValeur.csv
CREATE TABLE IF NOT EXISTS REQ_CODE_VALUE (
  TYP_DOM_VAL              STRING,
  COD_DOM_VAL              STRING,
  VAL_DOM_FRAN             STRING,
  snapshot_date            DATE,
  file_name                STRING,
  loaded_at_utc            TIMESTAMP_NTZ
);
