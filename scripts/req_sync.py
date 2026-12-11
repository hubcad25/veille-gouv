# /// script
# requires-python = ">=3.11"
# dependencies = ["snowflake-connector-python>=3.12"]
# ///
"""REQ sync: download the Registre des entreprises open-data ZIP when a newer one is published, load it.

New = last_modified of the ZIP on Données Québec (CKAN API) is later than the last REQ load, OK or
SKIPPED (a republished ZIP with the same snapshot is not downloaded again the next day). The ZIP itself comes from the Registraire's site, behind Cloudflare: scripted downloads
were answered 403 until December 2026, and pass since (tested 2026-12-11 from GitHub Actions). Every
request carries an identifying User-Agent, as announced to the Registraire (docs/courriel_req_2026-12-11.md).

Usage : uv run scripts/req_sync.py [--force] [--output FILE]
With --output, writes `loaded=true|false` for GitHub Actions (true only when a new snapshot was loaded).
"""

import argparse
import subprocess
import tempfile
import zipfile
from pathlib import Path

import req_load
import sf

ZIP_URL = ("https://www.registreentreprises.gouv.qc.ca/RQAnonymeGR/GR/GR03/"
           "GR03A2_22A_PIU_RecupDonnPub_PC/FichierDonneesOuvertes.aspx")
USER_AGENT = "veille-gouv/1.0 (hubertcadieux@gmail.com)"


def last_loaded_modified():
    with sf.connect() as conn:
        cur = conn.cursor()
        cur.execute("SELECT MAX(source_modified_utc) FROM INGESTION_LOG WHERE source = %s AND status IN ('OK', 'SKIPPED')",
                    (req_load.SOURCE,))
        return cur.fetchone()[0]


def download(dst):
    """curl, not urllib: the server can close the connection mid-file (urllib then returned 15 MB of 541
    without error); curl fails on a short body and resumes (-C -) on retry."""
    subprocess.run(["curl", "-sSf", "--retry", "5", "--retry-all-errors", "--retry-delay", "30", "-C", "-",
                    "-A", USER_AGENT, "-o", str(dst), ZIP_URL], check=True, timeout=3600)
    if not zipfile.is_zipfile(dst):
        raise RuntimeError(f"not a ZIP ({dst.stat().st_size} bytes)")
    print(f"downloaded {dst.stat().st_size / 1e6:.0f} MB", flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--force", action="store_true", help="download even if no newer ZIP is published")
    parser.add_argument("--output", help="file receiving loaded=true|false (GITHUB_OUTPUT format)")
    args = parser.parse_args()

    published = req_load.ckan_modified()
    loaded = last_loaded_modified()
    print(f"published {published}, last loaded {loaded}", flush=True)

    status = "NOTHING_NEW"
    if args.force or loaded is None or published > loaded:
        with tempfile.TemporaryDirectory() as tmp:
            zip_path = Path(tmp) / "JeuDonnees.zip"
            try:
                download(zip_path)
            except Exception as e:  # 403 from Cloudflare, timeout…: shown as ERROR in SOURCE_HEALTH
                with sf.connect() as conn:
                    req_load.log(conn.cursor(), "req/download", 0, "ERROR", None, f"download: {e}", published)
                raise
            status = req_load.load(zip_path, published)
    print(status)
    if args.output:
        with open(args.output, "a") as f:
            f.write(f"loaded={'true' if status == 'OK' else 'false'}\n")


if __name__ == "__main__":
    main()
