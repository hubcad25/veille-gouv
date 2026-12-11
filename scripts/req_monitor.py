# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""REQ monitor: is a new REQ snapshot needed?

REQ is loaded by req_sync.yml (see docs/sources/req.md): MARTS.SOURCE_HEALTH marks it LATE when
more than 2 % of recent SEAO supplier NEQs are missing from the latest snapshot, or when the last
publication loaded is older than 21 days (about twice a month expected). This script only reads that row; thresholds live in the view.

Usage : uv run scripts/req_monitor.py [--simulate] [--output FILE]
Prints the decision; with --output, writes `refresh=true|false` and the issue body for GitHub Actions.
"""

import argparse
import os

import sf


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--simulate", action="store_true", help="force the 'refresh needed' path (test the alert)")
    parser.add_argument("--output", help="file receiving refresh=… and body (GITHUB_OUTPUT format)")
    args = parser.parse_args()

    with sf.connect() as conn:
        cur = conn.cursor()
        cur.execute(
            """
            SELECT status, unknown_neq_pct, days_since_last_source_file, alert_after_days,
                   REGEXP_SUBSTR(last_ok_file, '[0-9]{4}-[0-9]{2}-[0-9]{2}') AS snapshot_date
            FROM VEILLE_GOUV.MARTS.SOURCE_HEALTH WHERE source = 'REQ'
            """
        )
        row = cur.fetchone()

    status, unknown_pct, age, alert_after, snapshot = row if row else ("LATE", None, None, None, None)
    refresh = status == "LATE" or args.simulate
    run_url = os.environ.get("RUN_URL", "(exécution locale)")
    body = "\n".join([
        "Le REQ est en retard : aucun nouveau snapshot chargé." if not args.simulate else "**Test** (`simulate`) : alerte forcée.",
        "",
        f"- NEQ des fournisseurs SEAO récents absents du REQ : **{unknown_pct} %** (seuil : 2 %)",
        f"- Publication chargée il y a **{age} jours** (seuil : {alert_after} jours)",
        f"- Dernier snapshot : {snapshot or 'aucun'}",
        f"- Statut SOURCE_HEALTH : {status}",
        f"- Run : {run_url}",
        "",
        "Vérifier les exécutions de REQ sync (`req_sync.yml`), ou la lancer à la main avec `force` ; un chargement ferme cette issue.",
    ])

    print(f"REQ {status}: unknown_neq_pct={unknown_pct} %, snapshot {snapshot}, {age} days → "
          f"{'refresh needed' if refresh else 'nothing to do'}")
    if args.output:
        with open(args.output, "a") as f:
            f.write(f"refresh={'true' if refresh else 'false'}\n")
            f.write(f"body<<EOF_BODY\n{body}\nEOF_BODY\n")


if __name__ == "__main__":
    main()
