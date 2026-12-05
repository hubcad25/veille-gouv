# /// script
# requires-python = ">=3.11"
# dependencies = ["streamlit>=1.40", "snowflake-connector-python[pandas]>=3.12", "altair>=5"]
# ///
"""Local pipeline health dashboard (temporary, until the site's /statut page).

Usage : uv run app/health.py
Reads MARTS.SOURCE_HEALTH and RAW.INGESTION_LOG with the read/load service user (scripts/sf.py).
Results are cached 10 min: each refresh resumes the warehouse for ~1 min.
"""

import sys
from pathlib import Path

import altair as alt
import pandas as pd
import streamlit as st

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "scripts"))
import sf  # noqa: E402

LOCAL_TZ = "America/Toronto"
STATUS_COLOR = {"OK": "#16a34a", "LATE": "#d97706", "ERROR": "#dc2626"}


@st.cache_data(ttl=600, show_spinner="Lecture de Snowflake…")
def query(sql):
    with sf.connect() as conn:
        df = conn.cursor().execute(sql).fetch_pandas_all()
    df.columns = df.columns.str.lower()
    return df


def local(ts):
    return pd.to_datetime(ts).tz_localize("UTC").tz_convert(LOCAL_TZ)


def source_card(row, log):
    color = STATUS_COLOR.get(row.status, "#64748b")
    st.markdown(
        f"<h3 style='margin-bottom:0'>{row.source} "
        f"<span style='background:{color};color:white;border-radius:6px;padding:2px 10px;font-size:0.7em'>"
        f"{row.status}</span></h3>",
        unsafe_allow_html=True,
    )

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Dernier fichier publié", f"il y a {row.days_since_last_source_file} j",
              f"alerte après {row.alert_after_days} j", delta_color="off")
    c2.metric("Lignes du dernier fichier", f"{row.last_row_count:,}".replace(",", " "),
              f"{row.last_row_count - row.avg_row_count_last_8:+,.0f} vs moy. 8 derniers".replace(",", " "),
              delta_color="off")
    c3.metric("Erreurs (30 j)", int(row.errors_last_30_days))
    if pd.notna(getattr(row, "unknown_neq_pct", None)):  # REQ: reload when > 2 %
        c4.metric("NEQ SEAO inconnus", f"{float(row.unknown_neq_pct):.2f} %", "recharger si > 2 %", delta_color="off")
    else:
        c4.metric("Fichiers chargés", len(log))

    st.caption(
        f"Dernier chargement : **{local(row.last_ok_loaded_at_utc):%Y-%m-%d %H:%M}** (heure de Montréal) · "
        f"`{row.last_ok_file.rstrip('/').split('/')[-1]}` · dernier changement de schéma : "
        f"`{row.last_schema_change_file.split('/')[-1] if pd.notna(row.last_schema_change_file) else '—'}`"
    )

    # Freshness gauge: days since last file vs expected cadence and alert threshold
    days, expected, alert = row.days_since_last_source_file, row.expected_days, row.alert_after_days
    st.progress(min(days / alert, 1.0), text=f"Fraîcheur : {days} j sur {alert} j (cadence attendue : {expected} j)")

    tab_rows, tab_schema, tab_log = st.tabs(["Lignes par fichier", "Versions du schéma", "Journal"])

    with tab_rows:
        chart = (
            alt.Chart(log)
            .mark_bar(color="#3b82f6")
            .encode(
                x=alt.X("published:T", title="Publication du fichier"),
                y=alt.Y("row_count:Q", title="Lignes"),
                tooltip=["file", alt.Tooltip("published:T", format="%Y-%m-%d"), "row_count"],
            )
            .properties(height=260)
        )
        st.altair_chart(chart, width="stretch")

    with tab_schema:
        versions = (
            log.sort_values("published")
            .assign(version=lambda d: (d.schema_hash != d.schema_hash.shift()).cumsum())
            .groupby(["version", "schema_hash"], as_index=False)
            .agg(from_file=("file", "first"), to_file=("file", "last"), files=("file", "count"))
        )
        st.dataframe(versions, hide_index=True, width="stretch")

    with tab_log:
        recent = log.sort_values("loaded_at_utc", ascending=False).head(50).assign(
            loaded=lambda d: d.loaded_at_utc.map(lambda t: f"{local(t):%Y-%m-%d %H:%M}")
        )
        st.dataframe(recent[["loaded", "file", "status", "row_count", "schema_hash", "message"]],
                     hide_index=True, width="stretch")


def main():
    st.set_page_config(page_title="Santé des pipelines", layout="wide")
    st.title("Santé des pipelines")
    if st.button("Rafraîchir"):
        query.clear()

    health = query("SELECT * FROM VEILLE_GOUV.MARTS.SOURCE_HEALTH ORDER BY source")
    log = query("""
        SELECT source, REGEXP_SUBSTR(file_name, '[^/]+$') AS file, status, row_count, schema_hash, message,
               loaded_at_utc, source_modified_utc AS published
        FROM VEILLE_GOUV.RAW.INGESTION_LOG
    """)

    for row in health.itertuples():
        source_card(row, log[log.source == row.source])
        st.divider()


if __name__ == "__main__":
    from streamlit import runtime

    if runtime.exists():
        main()
    else:  # `uv run app/health.py` → relaunch under `streamlit run`
        from streamlit.web import cli

        sys.argv = ["streamlit", "run", __file__, "--server.headless=true"]
        sys.exit(cli.main())
