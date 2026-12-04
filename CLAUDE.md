# Conventions veille-gouv (pour tout agent qui travaille dans ce repo)

## Langue
- Code, tables, colonnes, commentaires : **anglais**. Docs et messages de commit : **français**.
- Commits : jamais de ligne `Co-Authored-By` ni d'attribution Claude.

## Données
- Heures stockées en **UTC**, colonnes suffixées `_utc` (`SYSDATE()`, pas `CURRENT_TIMESTAMP()` : le compte est réglé sur Los Angeles). Conversion à l'affichage seulement.
- Les scripts se connectent avec le compte de service (`scripts/sf.py`, rôle `VEILLE_GOUV_LOADER`), jamais `ACCOUNTADMIN`.
- `RAW` n'est jamais modifié après chargement : on recharge, on ne corrige pas en place.
- Fichiers SQL : voir `sql/README.md` (numéro = ordre d'exécution, jamais renuméroté).

## Définition de terminé : ajouter ou modifier une source ou un pipeline
1. Chaque chargement écrit une ligne dans `RAW.INGESTION_LOG` (statut, lignes, empreinte, `source_modified_utc`), dans la même transaction que le `COPY`.
2. La source a sa ligne de cadence dans `MARTS.SOURCE_HEALTH` (`sql/05_source_health.sql`) : elle apparaît alors dans `scripts/ingestion_checks.py` et `app/health.py`.
3. Le schéma `docs/architecture/<flux>.R` est créé ou mis à jour **dans le même commit**, re-rendu (`Rscript docs/architecture/<flux>.R`), et l'image vérifiée. Règles : `docs/architecture/README.md` (trait plein = construit, pointillé = prévu ; flèche = sens des données).
4. Le tableau des tables de `docs/architecture/README.md` et la fiche `docs/sources/<source>.md` sont à jour (y compris les surprises trouvées dans les données).
5. Les contrôles passent : `uv run scripts/ingestion_checks.py --since <début du run, UTC>`.
