# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""1.8 Ingestion checks: exit 1 (and print why) when something needs a human.

- freshness : latest OK file of a source is older than its cadence (MARTS.SOURCE_HEALTH)
- schema    : a file loaded since --since has a different schema hash than the previous file
- reconcile : rows in the raw table ≠ row_count logged in INGESTION_LOG (partial load)
- double loads : more than one OK load under the same staged file name
- in-file duplicates : same (ocid, id) twice in a file loaded since --since. Across files it is
  normal:
  SEAO republishes the same release id with updated content.

Usage : uv run scripts/ingestion_checks.py --since 2026-12-04T14:00:00 [--source SEAO]
--source restricts the checks to some sources (a stale REQ must not fail the SEAO pipeline).
"""

import argparse
import sys

import sf

def source_filter(sources):
    """SQL fragment and params restricting a query to the selected sources (all when None)."""
    if not sources:
        return "TRUE", ()
    return f"source IN ({', '.join(['%s'] * len(sources))})", tuple(sources)


def check_freshness(cur, sources):
    # Thresholds live in MARTS.SOURCE_HEALTH (single definition of each source's cadence)
    cur.execute(
        """
        SELECT source, last_source_modified_utc, days_since_last_source_file, alert_after_days, unknown_neq_pct
        FROM VEILLE_GOUV.MARTS.SOURCE_HEALTH
        WHERE is_late AND {}
        """.format(source_filter(sources)[0]),
        source_filter(sources)[1],
    )
    return [
        f"{s}: latest file published {m} ({d} days ago, expected ≤ {a})"
        + (f", {u} % of recent SEAO supplier NEQs unknown (≤ 2 %)" if u is not None else "")
        for s, m, d, a, u in cur.fetchall()
    ]


def check_schema(cur, since, sources):
    cur.execute(
        """
        WITH ok AS (
          -- REQ (6 CSV) and CLQ (one file per endpoint/page) load several files per snapshot:
          -- compare each file with the same kind of file of the previous snapshot
          SELECT source, file_name, schema_hash, loaded_at_utc,
                 LAG(schema_hash) OVER (PARTITION BY source, series ORDER BY source_modified_utc, loaded_at_utc) AS prev_hash,
                 LAG(file_name)   OVER (PARTITION BY source, series ORDER BY source_modified_utc, loaded_at_utc) AS prev_file
          FROM (SELECT *, CASE WHEN source = 'REQ' THEN REGEXP_SUBSTR(file_name, '[^/]+$')
                                WHEN source LIKE 'CLQ%%' THEN REGEXP_SUBSTR(file_name, 'mandates_recent|search_[^/.]+|institutions')
                                ELSE '' END AS series
                FROM INGESTION_LOG WHERE status = 'OK')
        )
        SELECT source, file_name, prev_file FROM ok
        WHERE loaded_at_utc >= %s AND prev_hash IS NOT NULL AND schema_hash <> prev_hash AND {}
        ORDER BY source, file_name
        """.format(source_filter(sources)[0]),
        (since, *source_filter(sources)[1]),
    )
    return [f"{s}: schema changed in {f} (previous: {p})" for s, f, p in cur.fetchall()]


# Raw table(s) of each source; their file_name column matches INGESTION_LOG.file_name
RAW_TABLES = {
    "SEAO": ["SEAO_WEEKLY"],
    "REQ": ["REQ_COMPANY", "REQ_NAME", "REQ_ESTABLISHMENT", "REQ_MERGER_SPLIT",
            "REQ_CONTINUATION_TRANSFORMATION", "REQ_CODE_VALUE"],
    "CLQ": ["CLQ_MANDATES", "CLQ_INSTITUTIONS"],
    "CLQ_SIM": ["CLQ_MANDATES", "CLQ_INSTITUTIONS"],  # simulated loads; remove once the tables are truncated (activation)
}


def check_reconcile(cur, sources):
    problems = []
    for source, tables in RAW_TABLES.items():
        if sources and source not in sources:
            continue
        # A source never loaded may not have its tables yet (CLQ before sql/07_clq.sql is applied)
        cur.execute("SELECT COUNT(*) FROM INGESTION_LOG WHERE source = %s AND status = 'OK'", (source,))
        if not cur.fetchone()[0]:
            continue
        loaded_sql = " UNION ALL ".join(f"SELECT file_name, COUNT(*) AS n FROM {t} GROUP BY 1" for t in tables)
        cur.execute(
            f"""
            WITH logged AS (
              SELECT file_name, SUM(row_count) AS logged FROM INGESTION_LOG
              WHERE source = %s AND status = 'OK' GROUP BY 1
            ), loaded AS (
              SELECT file_name, SUM(n) AS loaded FROM ({loaded_sql}) GROUP BY 1
            )
            SELECT COALESCE(g.file_name, l.file_name), g.logged, l.loaded
            FROM logged g FULL OUTER JOIN loaded l ON g.file_name = l.file_name
            WHERE g.logged IS DISTINCT FROM l.loaded
            """,
            (source,),
        )
        problems += [f"{source}: {f} logged {g} rows, table has {l}" for f, g, l in cur.fetchall()]
    return problems


def check_double_loads(cur, sources):
    # Two OK loads under the same staged file name: their rows can no longer be told apart.
    # Totals still match in check_reconcile, so this is what catches it (case of the 22
    # SEAO files republished under the same name and loaded in the same run).
    cur.execute(
        """
        SELECT source, file_name, COUNT(*) FROM INGESTION_LOG
        WHERE status = 'OK' AND {} GROUP BY 1, 2 HAVING COUNT(*) > 1
        """.format(source_filter(sources)[0]),
        source_filter(sources)[1],
    )
    return [f"{s}: {f} loaded {n} times" for s, f, n in cur.fetchall()]


def check_in_file_duplicates(cur, since, sources):
    if sources and "SEAO" not in sources:
        return []
    # Only files loaded in this run: a past anomaly alerts once, not on every run
    cur.execute(
        """
        SELECT file_name, COUNT(*) FROM (
          SELECT w.file_name FROM SEAO_WEEKLY w
          JOIN INGESTION_LOG g ON g.file_name = w.file_name AND g.status = 'OK' AND g.loaded_at_utc >= %s
          GROUP BY w.file_name, w.data:ocid, w.data:id HAVING COUNT(*) > 1
        ) GROUP BY 1
        """,
        (since,),
    )
    return [f"SEAO: {n} duplicated (ocid, id) inside {f}" for f, n in cur.fetchall()]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--since", required=True, help="UTC timestamp: start of the sync run")
    parser.add_argument("--source", action="append", help="restrict to these sources (repeatable or comma list)")
    parser.add_argument("--simulate-failure", action="store_true", help="fail on purpose (test alerting)")
    args = parser.parse_args()
    sources = [x.strip().upper() for v in args.source or [] for x in v.split(",") if x.strip()] or None

    conn = sf.connect()
    cur = conn.cursor()
    problems = {
        "freshness": check_freshness(cur, sources),
        "schema": check_schema(cur, args.since, sources),
        "reconcile": check_reconcile(cur, sources),
        "double loads": check_double_loads(cur, sources),
        "in-file duplicates": check_in_file_duplicates(cur, args.since, sources),
    }
    conn.close()
    if args.simulate_failure:
        problems["simulated"] = ["failure requested with --simulate-failure"]

    failed = False
    for check, items in problems.items():
        print(f"{'FAIL' if items else 'ok  '}  {check}")
        for item in items[:20]:
            print(f"      - {item}")
        if len(items) > 20:
            print(f"      … and {len(items) - 20} more")
        failed |= bool(items)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
