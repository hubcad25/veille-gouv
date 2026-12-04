# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""1.3 SEAO sync: load every weekly SEAO file not yet in RAW.INGESTION_LOG.

A file is loaded when it has no OK row in the log, or when Données Québec
reports a newer last_modified than the one logged (corrected file).
The first run therefore backfills the full history (hebdo files since 2021).

Usage : uv run scripts/seao_sync.py [--dry-run] [--limit N]
Auth  : key pair of VEILLE_GOUV_LOADER_SVC (sql/04_loader_role.sql), path in
        SNOWFLAKE_PRIVATE_KEY_FILE (default ~/.config/snowflake/loader_rsa_key.p8).
"""

import argparse
import hashlib
import json
import os
import sys
import tempfile
import urllib.request
from datetime import date, datetime
from pathlib import Path

import snowflake.connector

CKAN = "https://www.donneesquebec.ca/recherche/api/3/action/package_show?id=systeme-electronique-dappel-doffres-seao"
SOURCE = "SEAO"
STAGE = "@VEILLE_GOUV.RAW.SEAO_STAGE"


def list_weekly_files():
    """Weekly JSON resources published on Données Québec, oldest first."""
    with urllib.request.urlopen(CKAN, timeout=60) as r:
        resources = json.load(r)["result"]["resources"]
    files = [
        {
            "name": res["name"].removesuffix(".json"),
            "url": res["url"],
            "modified": datetime.fromisoformat(res["last_modified"] or res["created"]),
        }
        for res in resources
        if res["name"].startswith("hebdo_") and res["name"].endswith(".json")
    ]
    return sorted(files, key=lambda f: f["name"])


def loaded_files(cur):
    """name → source_modified of the latest OK load, per file."""
    cur.execute(
        """
        SELECT REGEXP_SUBSTR(file_name, 'hebdo_[0-9_]+') AS name, MAX(source_modified)
        FROM INGESTION_LOG
        WHERE source = %s AND status = 'OK'
        GROUP BY 1
        """,
        (SOURCE,),
    )
    return dict(cur.fetchall())


def json_paths(node, prefix=()):
    """Every path in a JSON value, array indices replaced by "[]" (same as jq `paths`)."""
    items = node.items() if isinstance(node, dict) else enumerate(node) if isinstance(node, list) else ()
    for key, child in items:
        path = prefix + ("[]" if isinstance(key, int) else key,)
        yield ".".join(path)
        yield from json_paths(child, path)


def to_ndjson(src, dst):
    """One release per line; returns (row count, schema hash)."""
    with open(src) as f:
        releases = json.load(f)["releases"]
    paths = set()
    with open(dst, "w") as out:
        for release in releases:
            out.write(json.dumps(release, ensure_ascii=False) + "\n")
            paths.update(json_paths(release))
    schema = "".join(p + "\n" for p in sorted(paths))
    return len(releases), hashlib.md5(schema.encode()).hexdigest()


def log(cur, file_name, rows, status, schema_hash, message, modified):
    cur.execute(
        """
        INSERT INTO INGESTION_LOG
          (loaded_at, source, file_name, row_count, status, schema_hash, message, source_modified)
        SELECT SYSDATE(), %s, %s, %s, %s, %s, %s, %s
        """,
        (SOURCE, file_name, rows, status, schema_hash, message and message[:1000], modified),
    )


def load(cur, f, workdir):
    """Download, stage and COPY one file; COPY and log row commit together."""
    src = workdir / f"{f['name']}.json"
    ndjson = workdir / f"{f['name']}.ndjson"
    urllib.request.urlretrieve(f["url"], src)
    _, schema_hash = to_ndjson(src, ndjson)
    stage_dir = f"seao/{date.today().isoformat()}"
    file_name = f"{stage_dir}/{ndjson.name}.gz"  # PUT compresses with gzip

    cur.execute(f"PUT 'file://{ndjson}' '{STAGE}/{stage_dir}/' AUTO_COMPRESS = TRUE OVERWRITE = TRUE")
    try:
        cur.execute("BEGIN")
        cur.execute(
            f"""
            COPY INTO SEAO_WEEKLY (data, file_name, loaded_at)
            FROM (SELECT $1, METADATA$FILENAME, SYSDATE() FROM {STAGE}/{stage_dir}/)
            FILES = ('{ndjson.name}.gz')
            FORCE = TRUE
            """
        )
        rows = sum(r[3] for r in cur.fetchall())  # rows_loaded
        log(cur, file_name, rows, "OK", schema_hash, None, f["modified"])
        cur.execute("COMMIT")
    except Exception as e:
        cur.execute("ROLLBACK")
        log(cur, file_name, 0, "ERROR", schema_hash, str(e), f["modified"])
        raise
    finally:
        src.unlink(missing_ok=True)
        ndjson.unlink(missing_ok=True)
    return rows


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--dry-run", action="store_true", help="list files to load, load nothing")
    parser.add_argument("--limit", type=int, help="load at most N files")
    args = parser.parse_args()

    conn = snowflake.connector.connect(
        account=os.environ.get("SNOWFLAKE_ACCOUNT", "HLIGEJL-JAB17909"),
        user=os.environ.get("SNOWFLAKE_USER", "VEILLE_GOUV_LOADER_SVC"),
        authenticator="SNOWFLAKE_JWT",
        private_key_file=os.environ.get(
            "SNOWFLAKE_PRIVATE_KEY_FILE", str(Path.home() / ".config/snowflake/loader_rsa_key.p8")
        ),
        role="VEILLE_GOUV_LOADER",
        warehouse="VEILLE_GOUV_WH",
        database="VEILLE_GOUV",
        schema="RAW",
        enable_server_session_keep_alive_auto_detection=False,
    )
    cur = conn.cursor()

    done = loaded_files(cur)
    todo = [f for f in list_weekly_files() if f["name"] not in done or f["modified"] > (done[f["name"]] or datetime.min)]
    todo = todo[: args.limit] if args.limit else todo
    print(f"{len(todo)} file(s) to load")

    failures = 0
    with tempfile.TemporaryDirectory() as tmp:
        for f in todo:
            if args.dry_run:
                print(f"  would load {f['name']} (modified {f['modified']})")
                continue
            try:
                print(f"OK     {f['name']}: {load(cur, f, Path(tmp))} rows", flush=True)
            except Exception as e:
                failures += 1
                print(f"ERROR  {f['name']}: {e}", file=sys.stderr, flush=True)

    conn.close()
    sys.exit(1 if failures else 0)


if __name__ == "__main__":
    main()
