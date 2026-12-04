"""Snowflake connection for ingestion scripts (service user VEILLE_GOUV_LOADER_SVC, key pair)."""

import os
from pathlib import Path

import snowflake.connector


def connect():
    return snowflake.connector.connect(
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
