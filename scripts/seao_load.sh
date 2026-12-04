#!/usr/bin/env bash
# 1.2 Manual SEAO load: one weekly JSON file → RAW.SEAO_WEEKLY
# Usage: scripts/seao_load.sh hebdo_AAAAMMJJ_AAAAMMJJ.json
set -euo pipefail

src="$1"
name="$(basename "$src" .json)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# One release per line (NDJSON)
jq -c '.releases[]' "$src" > "$tmp/$name.ndjson"

snow stage copy "$tmp/$name.ndjson" "@VEILLE_GOUV.RAW.SEAO_STAGE/seao/$(date +%F)/" --overwrite

snow sql --schema RAW -q "
COPY INTO VEILLE_GOUV.RAW.SEAO_WEEKLY (data, file_name, loaded_at)
FROM (SELECT \$1, METADATA\$FILENAME, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ
      FROM @VEILLE_GOUV.RAW.SEAO_STAGE/seao/)
PATTERN = '.*$name\\.ndjson.*';
"
