# sql/

Infrastructure Snowflake, rejouable de zéro.

- **Numéro = ordre d'exécution**, pas thème : chaque fichier peut dépendre des précédents (même principe que les migrations Flyway ou schemachange). Le prochain fichier prend le numéro suivant, quelle que soit la source.
- **On ne renumérote jamais** un fichier existant.
- **Rejouable** : `CREATE ... IF NOT EXISTS`, `GRANT` idempotents. Le fichier décrit l'état actuel ; un changement sur un objet existant (renommage, nouvelle colonne) s'applique aussi par un `ALTER` exécuté une fois, noté en commentaire dans le fichier.
- **Exécution** : `snow sql -f sql/NN_nom.sql` (connexion admin `veille_gouv`).
- **Étape 2** : les vues et transformations (ex. `05_source_health.sql`) passent à dbt ; `sql/` ne garde que l'infrastructure (entrepôt, rôles, stages, tables RAW).

| Fichier | Contenu |
|---|---|
| `01_setup.sql` | entrepôt, resource monitor, base, schémas |
| `02_seao.sql` | SEAO : format de fichier, stage `SEAO_FILES`, table `SEAO_WEEKLY` |
| `03_ingestion_log.sql` | journal d'ingestion (toutes sources) |
| `04_loader_role.sql` | rôle et compte de service des scripts |
| `05_source_health.sql` | vue `MARTS.SOURCE_HEALTH` |
| `06_req.sql` | REQ : format CSV, stage `REQ_FILES`, 6 tables `REQ_*` |
| `07_clq.sql` | Carrefour Lobby : format JSON, stage `CLQ_FILES`, tables `CLQ_MANDATES`, `CLQ_INSTITUTIONS` (simulation : `source = CLQ_SIM`) |
