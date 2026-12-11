# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""1.5a REQ load: one open-data ZIP of the Registre des entreprises → 6 RAW.REQ_* tables (one snapshot).

The ZIP is downloaded by scripts/req_sync.py (GitHub Actions), which calls load(); this CLI loads a local ZIP.
snapshot_date = date of the CSV entries inside the ZIP. A snapshot already loaded is skipped.
The 6 COPY INTO and their 6 INGESTION_LOG rows commit together: all or nothing.

Usage : uv run scripts/req_load.py <JeuDonnees.zip> [--source-modified 2026-12-02T11:03:00]
Auth  : see sf.py (service user VEILLE_GOUV_LOADER_SVC, key pair).
"""

import argparse
import gzip
import hashlib
import json
import sys
import tempfile
import urllib.request
import zipfile
from datetime import date, datetime
from pathlib import Path

import sf

SOURCE = "REQ"
STAGE = "@VEILLE_GOUV.RAW.REQ_FILES"
CKAN = "https://www.donneesquebec.ca/recherche/api/3/action/package_show?id=registre-des-entreprises"
# CSV in the ZIP → raw table
TABLES = {
    "Entreprise.csv": "REQ_COMPANY",
    "Nom.csv": "REQ_NAME",
    "Etablissements.csv": "REQ_ESTABLISHMENT",
    "FusionScissions.csv": "REQ_MERGER_SPLIT",
    "ContinuationsTransformations.csv": "REQ_CONTINUATION_TRANSFORMATION",
    "DomaineValeur.csv": "REQ_CODE_VALUE",
}
META_COLUMNS = ["SNAPSHOT_DATE", "FILE_NAME", "LOADED_AT_UTC"]


def ckan_modified():
    """last_modified of the ZIP resource on Données Québec (no Cloudflare on the API)."""
    with urllib.request.urlopen(CKAN, timeout=60) as r:
        resources = json.load(r)["result"]["resources"]
    zips = [r for r in resources if (r.get("format") or "").upper() == "ZIP"]
    return datetime.fromisoformat(zips[0]["last_modified"] or zips[0]["created"])


def snapshot_date(zf):
    missing = set(TABLES) - set(zf.namelist())
    if missing:
        raise SystemExit(f"ZIP is missing {sorted(missing)}")
    return max(date(*zf.getinfo(name).date_time[:3]) for name in TABLES)


def compress(zf, name, dst):
    """Stream one CSV to gzip; returns (header columns, header MD5, data row count, sections).

    The ZIP of 2026-12-10 held two extracts per CSV, one after the other (2026-12-01, then 2026-12-09),
    the header repeated between them. Only the rows after the last header (latest extract) are kept.
    """
    with zf.open(name) as src:
        header = src.readline()
        key = header.decode("utf-8-sig").strip()
        repeats = [i for i, line in enumerate(src, 1) if line.decode("utf-8-sig").strip() == key]
    skip = repeats[-1] if repeats else 0  # data lines before the last header
    rows = 0
    with zf.open(name) as src, gzip.open(dst, "wb", compresslevel=6) as out:
        out.write(src.readline())
        for i, line in enumerate(src, 1):  # verified: no quoted newlines in these files
            if i > skip:
                out.write(line)
                rows += 1
    return key.split(","), hashlib.md5(key.encode()).hexdigest(), rows, len(repeats) + 1


def table_columns(cur, table):
    cur.execute(
        """
        SELECT column_name FROM VEILLE_GOUV.INFORMATION_SCHEMA.COLUMNS
        WHERE table_schema = 'RAW' AND table_name = %s ORDER BY ordinal_position
        """,
        (table,),
    )
    return [c for (c,) in cur.fetchall() if c not in META_COLUMNS]


def log(cur, file_name, rows, status, schema_hash, message, modified):
    cur.execute(
        """
        INSERT INTO INGESTION_LOG
          (loaded_at_utc, source, file_name, row_count, status, schema_hash, message, source_modified_utc)
        SELECT SYSDATE(), %s, %s, %s, %s, %s, %s, %s
        """,
        (SOURCE, file_name, rows, status, schema_hash, message and message[:1000], modified),
    )


def load(zip_path, modified=None):
    """Load one ZIP as a snapshot; returns "OK" or "SKIPPED" (snapshot already loaded)."""
    zf = zipfile.ZipFile(zip_path)
    snap = snapshot_date(zf)
    modified = modified or ckan_modified()
    stage_dir = f"req/{snap.isoformat()}"
    print(f"snapshot {snap} (published {modified})", flush=True)

    conn = sf.connect()
    cur = conn.cursor()

    cur.execute(
        "SELECT COUNT(*) FROM INGESTION_LOG WHERE source = %s AND status = 'OK' AND file_name LIKE %s",
        (SOURCE, f"{stage_dir}/%"),
    )
    if cur.fetchone()[0]:
        log(cur, f"{stage_dir}/", 0, "SKIPPED", None, "Snapshot already loaded", modified)
        print(f"SKIPPED: snapshot {snap} already in INGESTION_LOG")
        conn.close()
        return "SKIPPED"

    files = {}
    with tempfile.TemporaryDirectory() as tmp:
        for name, table in TABLES.items():
            gz = Path(tmp) / f"{name}.gz"
            header, schema_hash, rows, sections = compress(zf, name, gz)
            expected = table_columns(cur, table)
            if header != expected:  # source format changed: stop before loading anything
                msg = f"{name} header {header} != {table} columns {expected}"
                log(cur, f"{stage_dir}/{gz.name}", 0, "ERROR", schema_hash, msg, modified)
                raise SystemExit(msg)
            cur.execute(f"PUT 'file://{gz}' '{STAGE}/{stage_dir}/' AUTO_COMPRESS = FALSE OVERWRITE = TRUE")
            files[name] = (table, header, schema_hash, rows, f"{stage_dir}/{gz.name}")
            print(f"staged {gz.name}: {rows} rows" + (f" (last of {sections} extracts)" if sections > 1 else ""),
                  flush=True)

    try:
        cur.execute("BEGIN")
        for name, (table, header, schema_hash, rows, file_name) in files.items():
            select = ", ".join(f"${i}" for i in range(1, len(header) + 1))
            cur.execute(
                f"""
                COPY INTO {table} ({", ".join(header)}, snapshot_date, file_name, loaded_at_utc)
                FROM (SELECT {select}, TO_DATE(%s), METADATA$FILENAME, SYSDATE() FROM {STAGE}/{stage_dir}/)
                FILES = ('{Path(file_name).name}')
                FORCE = TRUE
                ON_ERROR = ABORT_STATEMENT
                """,
                (snap.isoformat(),),
            )
            loaded = sum(r[3] for r in cur.fetchall())  # rows_loaded
            if loaded != rows:
                raise RuntimeError(f"{name}: {loaded} rows loaded, {rows} in the file")
            log(cur, file_name, loaded, "OK", schema_hash, None, modified)
            print(f"OK     {table}: {loaded} rows", flush=True)
        cur.execute("COMMIT")
    except Exception as e:
        cur.execute("ROLLBACK")
        for _, (_, _, schema_hash, _, file_name) in files.items():
            log(cur, file_name, 0, "ERROR", schema_hash, str(e), modified)
        print(f"ERROR  {e}", file=sys.stderr)
        sys.exit(1)
    finally:
        cur.execute(f"ALTER STAGE {STAGE.lstrip('@')} REFRESH")  # directory table, shown in Snowsight
        conn.close()
    return "OK"


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("zip", type=Path)
    parser.add_argument("--source-modified", type=datetime.fromisoformat,
                        help="publication date (UTC) of the ZIP; default: Données Québec API")
    args = parser.parse_args()
    load(args.zip, args.source_modified)


if __name__ == "__main__":
    main()
