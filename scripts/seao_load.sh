#!/usr/bin/env bash
# 1.2 Manual SEAO load: one weekly JSON file → RAW.SEAO_WEEKLY, logged in RAW.INGESTION_LOG
# Usage: scripts/seao_load.sh hebdo_AAAAMMJJ_AAAAMMJJ.json
set -euo pipefail

# Least-privilege service account (sql/04_loader_role.sql); override for other setups
export SNOWFLAKE_DEFAULT_CONNECTION_NAME="${SNOWFLAKE_DEFAULT_CONNECTION_NAME:-veille_gouv_loader}"

src="$1"
name="$(basename "$src" .json)"
stage_path="seao/$(date +%F)/$name.ndjson"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# Write one row to RAW.INGESTION_LOG
log() { # status row_count message
  local msg="${3//\'/\'\'}"
  snow sql --schema RAW -q "
  INSERT INTO VEILLE_GOUV.RAW.INGESTION_LOG
  SELECT CURRENT_TIMESTAMP()::TIMESTAMP_NTZ, 'SEAO', '$stage_path', $2, '$1', '$schema_hash', NULLIF('${msg:0:1000}', '');
  " > /dev/null
}

# One release per line (NDJSON)
jq -c '.releases[]' "$src" > "$tmp/$name.ndjson"

# Schema fingerprint: MD5 of the unique JSON paths across releases (array indices removed)
schema_hash="$(jq -r 'paths | map(if type == "number" then "[]" else . end) | join(".")' "$tmp/$name.ndjson" \
  | sort -u | md5sum | cut -d' ' -f1)"

# Skip files already loaded (a re-upload gets a new checksum, so COPY alone would duplicate)
done_count="$(snow sql --format json -q "
SELECT COUNT(*) AS n FROM VEILLE_GOUV.RAW.INGESTION_LOG
WHERE source = 'SEAO' AND status = 'OK' AND file_name LIKE '%/$name.ndjson%';
" | jq '.[0].N')"
if [ "$done_count" -gt 0 ]; then
  log SKIPPED 0 "Already loaded"
  echo "SKIPPED: $name already in INGESTION_LOG"
  exit 0
fi

snow stage copy "$tmp/$name.ndjson" "@VEILLE_GOUV.RAW.SEAO_STAGE/$(dirname "$stage_path")/" --overwrite

if ! out="$(snow sql --schema RAW --format json -q "
COPY INTO VEILLE_GOUV.RAW.SEAO_WEEKLY (data, file_name, loaded_at)
FROM (SELECT \$1, METADATA\$FILENAME, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ
      FROM @VEILLE_GOUV.RAW.SEAO_STAGE/seao/)
PATTERN = '.*$name\\.ndjson.*';
" 2>&1)"; then
  log ERROR 0 "$out"
  echo "$out" >&2
  exit 1
fi

rows="$(jq '[.[].rows_loaded // 0] | add' <<< "$out")"
if [ "$rows" -gt 0 ]; then status=OK; else status=SKIPPED; fi
log "$status" "$rows" ""
echo "$status: $rows rows loaded from $stage_path"
