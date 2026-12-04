# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""1.8 Ingestion checks: exit 1 (and print why) when something needs a human.

- freshness : latest OK file of a source is older than its expected cadence
- schema    : a file loaded since --since has a different schema hash than the previous file
- reconcile : rows in the raw table ≠ row_count logged in INGESTION_LOG (double or partial load)
- in-file duplicates : same (ocid, id) twice in a file loaded since --since. Across files it is
  normal:
  SEAO republishes the same release id with updated content.

Usage : uv run scripts/ingestion_checks.py --since 2026-12-04T14:00:00
"""

import argparse
import sys

import sf

# Maximum age (days) of the latest OK file before alerting
CADENCE_DAYS = {"SEAO": 10}


def check_freshness(cur):
    problems = []
    for source, days in CADENCE_DAYS.items():
        cur.execute(
            """
            SELECT MAX(source_modified), DATEDIFF('day', MAX(source_modified), SYSDATE())
            FROM INGESTION_LOG WHERE source = %s AND status = 'OK'
            """,
            (source,),
        )
        latest, age = cur.fetchone()
        if latest is None or age > days:
            problems.append(f"{source}: latest file published {latest} ({age} days ago, expected ≤ {days})")
    return problems


def check_schema(cur, since):
    cur.execute(
        """
        WITH ok AS (
          SELECT source, file_name, schema_hash, loaded_at,
                 LAG(schema_hash) OVER (PARTITION BY source ORDER BY source_modified, loaded_at) AS prev_hash,
                 LAG(file_name)   OVER (PARTITION BY source ORDER BY source_modified, loaded_at) AS prev_file
          FROM INGESTION_LOG WHERE status = 'OK'
        )
        SELECT source, file_name, prev_file FROM ok
        WHERE loaded_at >= %s AND prev_hash IS NOT NULL AND schema_hash <> prev_hash
        ORDER BY source, file_name
        """,
        (since,),
    )
    return [f"{s}: schema changed in {f} (previous: {p})" for s, f, p in cur.fetchall()]


def check_reconcile(cur):
    cur.execute(
        """
        WITH logged AS (
          SELECT file_name, SUM(row_count) AS logged FROM INGESTION_LOG
          WHERE source = 'SEAO' AND status = 'OK' GROUP BY 1
        ), loaded AS (
          SELECT file_name, COUNT(*) AS loaded FROM SEAO_WEEKLY GROUP BY 1
        )
        SELECT COALESCE(g.file_name, l.file_name), g.logged, l.loaded
        FROM logged g FULL OUTER JOIN loaded l ON g.file_name = l.file_name
        WHERE g.logged IS DISTINCT FROM l.loaded
        """
    )
    return [f"SEAO: {f} logged {g} rows, table has {l}" for f, g, l in cur.fetchall()]


def check_in_file_duplicates(cur, since):
    # Only files loaded in this run: older quirks were already reported (e.g. hebdo_20220606_20220612)
    cur.execute(
        """
        SELECT file_name, COUNT(*) FROM (
          SELECT w.file_name FROM SEAO_WEEKLY w
          JOIN INGESTION_LOG g ON g.file_name = w.file_name AND g.status = 'OK' AND g.loaded_at >= %s
          GROUP BY w.file_name, w.data:ocid, w.data:id HAVING COUNT(*) > 1
        ) GROUP BY 1
        """,
        (since,),
    )
    return [f"SEAO: {n} duplicated (ocid, id) inside {f}" for f, n in cur.fetchall()]


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--since", required=True, help="UTC timestamp: start of the sync run")
    parser.add_argument("--simulate-failure", action="store_true", help="fail on purpose (test alerting)")
    args = parser.parse_args()

    conn = sf.connect()
    cur = conn.cursor()
    problems = {
        "freshness": check_freshness(cur),
        "schema": check_schema(cur, args.since),
        "reconcile": check_reconcile(cur),
        "in-file duplicates": check_in_file_duplicates(cur, args.since),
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
