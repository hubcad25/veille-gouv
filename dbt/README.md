# dbt/

Transformations `RAW` → `STAGING` (vues, plus les tables de résolution d'entités) → `MARTS` (tables), dbt Core.

- **Compte** : `VEILLE_GOUV_TRANSFORMER_SVC`, rôle `VEILLE_GOUV_TRANSFORMER` (`sql/08_transformer_role.sql`) : lit `RAW`, crée et remplace dans `STAGING` et `MARTS`. Clé : `~/.config/snowflake/transformer_rsa_key.p8` (ou `SNOWFLAKE_PRIVATE_KEY_FILE`).
- **Schémas** : `STAGING` et `MARTS` tels quels (macro `generate_schema_name`), pas de préfixe `<target>_`.
- **Tests** : génériques maison dans `tests/generic` (`valid_neq`, `non_negative`, `unique_combination`, pas de dbt_utils), test singulier sur les montants par ligne. NEQ fournisseur inconnu du REQ = `warn`.
- **Résolution d'entités** (`models/intermediate`, tables dans `STAGING`) : `int_req__postal_codes` (1 NEQ × 1 code postal du REQ, siège + établissements) ; `int_organisation__name_matches` relie chaque clé fournisseur SEAO à son organisation (`match_method` : `neq`, `name_exact` = nom normalisé égal au nom légal d'un seul NEQ du REQ, `name_tiebreak_status` / `name_tiebreak_postal` = plusieurs NEQ départagés par nom légal actuel + immatriculée, sinon code postal commun, désaccords tranchés par les dates, `other_name_postal` = autre nom d'un seul NEQ + code postal commun, `unmatched` = clé `NAME:` + nom normalisé ; consortiums jamais rattachés à une firme membre). Macro `normalize_name`, même code sur SEAO et REQ. Tests singuliers sur le format des clés résolues et des codes postaux.
- **Marts** : `fct_contrat` (1 adjudication SEAO, fournisseur résolu + `match_method`) et `dim_organisation` (1 organisation, clé NEQ sinon `NAME:` + nom normalisé ; plusieurs fiches SEAO regroupées : `seao_key_count`), en tables dans `MARTS`. Clé fournisseur publiée : macro `seao_supplier_key`.
- **Automatique** : `.github/workflows/dbt_build.yml` lance `dbt build` après chaque `SEAO sync` réussi (`workflow_run`) et à la fin de `/req-update` (`gh workflow run dbt_build.yml`). Clé : secret `SNOWFLAKE_TRANSFORMER_PRIVATE_KEY` (environnement `snowflake`). Échec → issue « Pipeline en échec : dbt build » (label `pipeline`). Option `simulate_failure` : fait échouer `assert_no_simulated_failure` pour tester l'alerte.
- **Santé** : chaque `dbt build` complet (sans `--select`) écrit 1 ligne dans `RAW.INGESTION_LOG` (`source = DBT`, hook `on-run-end`, macro `log_dbt_run`) ; ligne `DBT` de `MARTS.SOURCE_HEALTH` (cadence 7 j, `ERROR` si un modèle ou un test échoue, un `warn` reste OK).
- **Sources** : `models/sources.yml` (SEAO, REQ). Lobby ajouté à l'étape 4.

```bash
cd dbt
uv run dbt debug --profiles-dir .
uv run dbt build --profiles-dir .
```
