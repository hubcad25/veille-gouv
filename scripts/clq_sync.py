# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""CLQ sync: one daily snapshot of Carrefour Lobby Québec → RAW.CLQ_MANDATES + RAW.CLQ_INSTITUTIONS.

Each API response becomes one NDJSON file (one record per line, JSON kept as received):
  mandates/recent and search → CLQ_MANDATES (endpoint column; their field names differ, kept as is)
  ed/catalogs/institutions   → CLQ_INSTITUTIONS
Files are staged under clq/<snapshot_date>/; all COPY INTO and their INGESTION_LOG rows commit
together. A snapshot already loaded is skipped (one per day).

The API is NOT authorized yet (terms of use art. 3.3, docs/sources/lobby.md): only --from-files
works, and it loads into the same tables with source = CLQ_SIM (stage clq_sim/<date>/), which
MARTS.SOURCE_HEALTH does not track; the tables are truncated (admin) before the first real load. Never call the real API before written authorization.

Usage : uv run scripts/clq_sync.py --from-files data/samples/lobby [--dry-run]
        uv run scripts/clq_sync.py --api            (after authorization, see docs/sources/lobby.md)
Auth  : see sf.py (service user VEILLE_GOUV_LOADER_SVC, key pair).
"""

import argparse
import hashlib
import json
import sys
import tempfile
from dataclasses import dataclass
from datetime import UTC, date, datetime
from pathlib import Path

STAGE = "@VEILLE_GOUV.RAW.CLQ_FILES"
# endpoint → (raw table, key holding the records in the response; None = the response is the list)
ENDPOINTS = {
    "mandates/recent": ("CLQ_MANDATES", "results"),
    "search": ("CLQ_MANDATES", "items"),
    "institutions": ("CLQ_INSTITUTIONS", None),
}


@dataclass
class Response:
    """One API response, as received."""
    endpoint: str          # key of ENDPOINTS
    name: str              # staged file stem, unique within a snapshot (e.g. mandates_recent_001)
    payload: object        # parsed JSON body, untouched
    fetched_at: datetime   # UTC, naive; logged as source_modified_utc


def read_files(directory):
    """Simulation: sample files saved from the API, treated as today's responses.

    mandats_recents*.json → mandates/recent, recherche_<term>.json → search,
    catalogue_institutions*.json → institutions. fetched_at = file modification time.
    """
    responses = []
    for path in sorted(Path(directory).glob("*.json")):
        stem = path.stem
        if stem.startswith("mandats_recents"):
            endpoint, name = "mandates/recent", f"mandates_recent_{sum(r.endpoint == 'mandates/recent' for r in responses) + 1:03d}"
        elif stem.startswith("recherche_"):
            endpoint, name = "search", "search_" + stem.removeprefix("recherche_")
        elif stem.startswith("catalogue_institutions"):
            endpoint, name = "institutions", "institutions"
        else:
            print(f"ignored {path.name}: unknown endpoint", file=sys.stderr)
            continue
        fetched_at = datetime.fromtimestamp(path.stat().st_mtime, UTC).replace(tzinfo=None)
        responses.append(Response(endpoint, name, json.loads(path.read_text()), fetched_at))
    return responses


def read_api():
    """Fetch today's snapshot from the Carrefour Lobby API. NOT IMPLEMENTED: not authorized yet.

    Must return a list of Response, same shape as read_files():
      - "mandates/recent": POST /public-api/mandates/recent, body {"nextToken": <token|null>};
        one Response per page (name mandates_recent_001, _002, …), payload = the body as
        received ({"results": [...], "continuationToken": ...}). Follow continuationToken until
        the page reaches mandates already published in the previous snapshot (publishedDate),
        or until it is null.
      - "institutions": GET /ed/catalogs/institutions, one Response named "institutions",
        payload = the list as received (~2173 entries).
      - "search" (optional): POST /public-api/search, payload {"total", "items"}; only for
        targeted queries (e.g. by NEQ), name search_<term>.
      fetched_at = UTC time of the call (naive datetime). Throttle (≥ 2 s between calls) and
      use the credentials/endpoint given by the authorization, not the website's key.
    """
    raise NotImplementedError(
        "Carrefour Lobby API access is not authorized yet (terms of use art. 3.3). "
        "Implement read_api() once written authorization is obtained; see docs/sources/lobby.md."
    )


def json_paths(node, prefix=()):
    """Every path in a JSON value, array indices replaced by "[]" (same as seao_sync.py)."""
    items = node.items() if isinstance(node, dict) else enumerate(node) if isinstance(node, list) else ()
    for key, child in items:
        path = prefix + ("[]" if isinstance(key, int) else key,)
        yield ".".join(path)
        yield from json_paths(child, path)


def to_ndjson(response, dst):
    """One record per line; returns (row count, schema hash)."""
    key = ENDPOINTS[response.endpoint][1]
    records = response.payload[key] if key else response.payload
    if not isinstance(records, list):
        raise ValueError(f"{response.name}: expected a list of records, got {type(records).__name__}")
    paths = set()
    with open(dst, "w") as out:
        for record in records:
            out.write(json.dumps(record, ensure_ascii=False) + "\n")
            paths.update(json_paths(record))
    schema = "".join(p + "\n" for p in sorted(paths))
    return len(records), hashlib.md5(schema.encode()).hexdigest()


def log(cur, source, file_name, rows, status, schema_hash, message, modified):
    cur.execute(
        """
        INSERT INTO INGESTION_LOG
          (loaded_at_utc, source, file_name, row_count, status, schema_hash, message, source_modified_utc)
        SELECT SYSDATE(), %s, %s, %s, %s, %s, %s, %s
        """,
        (source, file_name, rows, status, schema_hash, message and message[:1000], modified),
    )


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    reader = parser.add_mutually_exclusive_group(required=True)
    reader.add_argument("--from-files", type=Path, metavar="DIR", help="simulate with saved responses (source CLQ_SIM)")
    reader.add_argument("--api", action="store_true", help="call the API (not authorized yet)")
    parser.add_argument("--dry-run", action="store_true", help="read and convert, load nothing")
    args = parser.parse_args()

    sim = args.from_files is not None
    source, prefix = ("CLQ_SIM", "clq_sim") if sim else ("CLQ", "clq")
    snap = datetime.now(UTC).date()
    stage_dir = f"{prefix}/{snap.isoformat()}"

    responses = read_files(args.from_files) if sim else read_api()
    if not responses:
        raise SystemExit("no response to load")
    print(f"{source} snapshot {snap}: {len(responses)} response(s)", flush=True)

    with tempfile.TemporaryDirectory() as tmp:
        files = []  # (response, table, ndjson path, rows, schema hash)
        for r in responses:
            ndjson = Path(tmp) / f"{r.name}.ndjson"
            rows, schema_hash = to_ndjson(r, ndjson)
            files.append((r, ENDPOINTS[r.endpoint][0], ndjson, rows, schema_hash))
            print(f"  {r.endpoint:16} {ndjson.name:32} → {ENDPOINTS[r.endpoint][0]}: {rows} rows", flush=True)
        if args.dry_run:
            return

        import sf  # only needed to load

        conn = sf.connect()
        cur = conn.cursor()
        cur.execute(
            "SELECT COUNT(*) FROM INGESTION_LOG WHERE source = %s AND status = 'OK' AND file_name LIKE %s",
            (source, f"{stage_dir}/%"),
        )
        if cur.fetchone()[0]:
            log(cur, source, f"{stage_dir}/", 0, "SKIPPED", None, "Snapshot already loaded", max(r.fetched_at for r in responses))
            print(f"SKIPPED: snapshot {snap} already in INGESTION_LOG ({source})")
            conn.close()
            return

        for _, _, ndjson, _, _ in files:
            cur.execute(f"PUT 'file://{ndjson}' '{STAGE}/{stage_dir}/' AUTO_COMPRESS = TRUE OVERWRITE = TRUE")

    try:
        cur.execute("BEGIN")
        for r, table, ndjson, rows, schema_hash in files:
            endpoint_col, endpoint_val = (", endpoint", ", %s") if table.startswith("CLQ_MANDATES") else ("", "")
            cur.execute(
                f"""
                COPY INTO {table} (data{endpoint_col}, snapshot_date, file_name, loaded_at_utc)
                FROM (SELECT $1{endpoint_val}, TO_DATE(%s), METADATA$FILENAME, SYSDATE() FROM {STAGE}/{stage_dir}/)
                FILES = ('{ndjson.name}.gz')
                FORCE = TRUE
                ON_ERROR = ABORT_STATEMENT
                """,
                ((r.endpoint,) if endpoint_col else ()) + (snap.isoformat(),),
            )
            loaded = sum(row[3] for row in cur.fetchall())  # rows_loaded
            if loaded != rows:
                raise RuntimeError(f"{ndjson.name}: {loaded} rows loaded, {rows} in the file")
            log(cur, source, f"{stage_dir}/{ndjson.name}.gz", loaded, "OK", schema_hash, None, r.fetched_at)
            print(f"OK     {table} ← {ndjson.name}.gz: {loaded} rows", flush=True)
        cur.execute("COMMIT")
    except Exception as e:
        cur.execute("ROLLBACK")
        for r, _, ndjson, _, schema_hash in files:
            log(cur, source, f"{stage_dir}/{ndjson.name}.gz", 0, "ERROR", schema_hash, str(e), r.fetched_at)
        print(f"ERROR  {e}", file=sys.stderr)
        sys.exit(1)
    finally:
        cur.execute(f"ALTER STAGE {STAGE.lstrip('@')} REFRESH")  # directory table, shown in Snowsight
        conn.close()


if __name__ == "__main__":
    main()
